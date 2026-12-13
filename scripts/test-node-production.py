#!/usr/bin/env python3
"""Exercise the real production image/storage in an isolated Compose project.
Never run against an existing installation; all resources use a random project.
"""
import hashlib
import json
import os
import re
from pathlib import Path
import secrets
import shutil
import subprocess
import tempfile
import time

ROOT=Path(__file__).resolve().parent.parent
SERVER=ROOT/'services/loom_server'
revision=subprocess.check_output(['git','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip()
installer=(SERVER/'scripts/linux/install-production.sh').read_text()
write_env=installer[installer.index('write_env()'):installer.index('set_env_value()',installer.index('write_env()'))]
random_secret=installer[installer.index('random_secret()'):installer.index('port_in_use()',installer.index('random_secret()'))]
project='loom-runtime-fixture-'+secrets.token_hex(6)

def run(args, **kwargs):
    return subprocess.run(args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,timeout=600,**kwargs)

with tempfile.TemporaryDirectory(prefix='loom-production-fixture-') as temp:
    home=Path(temp)/'server'
    # Stage through the actual installer allowlist. A whole checkout conceals
    # files omitted from the installed Docker build context.
    fixture_repo=Path(temp)/'source'; (fixture_repo/'scripts').mkdir(parents=True)
    (fixture_repo/'scripts/install-loom-node.sh').write_text('# isolated fixture bootstrap\n')
    (fixture_repo/'.loom-verified-source').write_text(revision+'\n')
    copy_bundle=installer[installer.index('copy_bundle()'):installer.index('write_env()')]
    stage='set -euo pipefail\n'+copy_bundle+r"""
SOURCE_ROOT="$1"; SCRIPT_DIR="$SOURCE_ROOT/scripts/linux"; REPO_ROOT="$2"; INSTALL_DIR="$3"; VERIFIED_COMMIT="$4"
NODE_IMAGE_COMMIT="$4"
resolve_node_image_release(){ :; }
loom_require_root_owned(){ return 1; }
ui_warn(){ :; }
build_or_install_manager(){ :; }
write_launcher(){ :; }
copy_bundle
"""
    staged=run(['bash','-c',stage,'fixture',str(SERVER),str(fixture_repo),str(home),revision])
    if staged.returncode: raise RuntimeError('Installed production bundle staging failed: '+staged.stderr)
    body='set -euo pipefail\n'+random_secret+write_env+'\nINSTALL_DIR="$1"; INSTALL_COMMIT="$2"; NODE_IMAGE_COMMIT="$2"; DOMAIN=chat.example.org; PROXY_MODE=nginx; OPERATOR_NAME="Example operator"; JURISDICTION=Unspecified; REGISTRATION=approval; FEDERATION=trusted; write_env\n'
    result=run(['bash','-c',body,'fixture',str(home),revision])
    if result.returncode:raise RuntimeError('Production environment generation failed')
    env_path=home/'deploy/.env'
    env_path.write_text(env_path.read_text().replace('LOOM_HOST_PORT=7483','LOOM_HOST_PORT=0')+'LOOM_BUILD_COMMIT='+revision+'\n')
    selected_profile=os.environ.get('LOOM_TEST_DOWNLOAD_PROFILE','official')
    if selected_profile not in ('official','liara','arvan'): raise ValueError('Unknown fixture download profile')
    go_mirror=os.environ.get('LOOM_TEST_GO_MIRROR','profile')
    if go_mirror not in ('profile','official','liara','runflare','parspack','goproxy-cn'): raise ValueError('Unknown Go mirror')
    helper=SERVER/'scripts/linux/download-sources.sh'
    policy=run(['bash','-c', 'source "$1"; loom_download_profile "$2"; loom_go_mirror "$3"; printf "LOOM_DOCKER_PREFIX=%s\\nLOOM_GO_PROXY=%s\\nLOOM_NPM_REGISTRY=%s\\nLOOM_ALPINE_MIRROR=%s\\n" "$LOOM_DOCKER_PREFIX" "$LOOM_GO_PROXY" "$LOOM_NPM_REGISTRY" "$LOOM_ALPINE_MIRROR"', 'fixture', str(helper), selected_profile, go_mirror])
    if policy.returncode: raise RuntimeError('Fixture download policy failed')
    env_path.write_text(env_path.read_text()+policy.stdout)
    original=env_path.read_bytes()
    test_override=home/'deploy/docker-compose.test-build.yml'
    test_override.write_text(f"""services:
  minio:
    image: loom-test-minio:{revision}
    pull_policy: build
    build:
      context: ..
      dockerfile: deploy/Dockerfile.storage
  minio-init:
    image: loom-test-node-init:{revision}
    pull_policy: build
    build:
      context: ..
      dockerfile: deploy/Dockerfile
      args:
        LOOM_BUILD_COMMIT: {revision}
        LOOM_RELEASE_VERSION: 0.2.0-alpha.1
  loom-node:
    image: loom-test-node:{revision}
    pull_policy: build
    build:
      context: ..
      dockerfile: deploy/Dockerfile
      args:
        LOOM_BUILD_COMMIT: {revision}
        LOOM_RELEASE_VERSION: 0.2.0-alpha.1
""")
    compose=['docker','compose','--project-name',project,'--env-file',str(env_path),'-f',str(home/'deploy/docker-compose.production.yml'),'-f',str(test_override)]
    def safe_output(text):
        for line in original.decode().splitlines():
            if '=' in line:
                key,value=line.split('=',1)
                if any(name in key for name in ['PASSWORD','TOKEN','SECRET','ACCESS_KEY']) and value:
                    text=text.replace(value,'[redacted]')
        return re.sub(r'postgres(?:ql)?://[^\s]+','[database URL]',text)[-5000:]
    def operation(args):
        result=run(compose+args)
        if result.returncode:raise RuntimeError('Isolated production fixture operation failed: '+' '.join(args[:3])+'\n'+safe_output(result.stderr))
        return result.stdout.strip()
    # Real Compose interpolation: mirror selection must reach every builder and
    # runtime image without changing the daemon or any shared service.
    for profile, prefix in [('liara', 'docker-mirror.liara.ir/'), ('arvan', 'docker.arvancloud.ir/')]:
        profile_env=home/'deploy'/('fixture-'+profile+'.env')
        profile_env.write_text(original.decode()+'LOOM_DOCKER_PREFIX='+prefix+'\nLOOM_GO_PROXY=https://package-mirror.liara.ir/repository/go/\nLOOM_NPM_REGISTRY=https://package-mirror.liara.ir/repository/npm/\nLOOM_ALPINE_MIRROR=https://linux-mirror.liara.ir/repository/alpine\n')
        command=['docker','compose','--env-file',str(profile_env),'-f',str(home/'deploy/docker-compose.production.yml'), 'config', '--format', 'json']
        result=run(command)
        if result.returncode: raise RuntimeError('Mirror Compose configuration rejected: '+profile)
        services=json.loads(result.stdout)['services']
        if services['postgres']['image'] != prefix+'postgres:17-alpine@sha256:b0f9560a2de083e2cc7382e75f808c7381a32852a7ec49117deedb300e552b24': raise RuntimeError('PostgreSQL mirror missing')
        if services['minio']['image'] != 'ghcr.io/0800x/loom-minio:'+revision: raise RuntimeError('MinIO image is not commit-pinned')
        for service in ('minio', 'minio-init', 'loom-node'):
            if services[service].get('pull_policy') != 'always': raise RuntimeError('Release image must always be pulled: '+service)
            if 'build' in services[service]: raise RuntimeError('Production Compose must not build images on the server: '+service)
        if services['minio-init']['image'] != 'ghcr.io/0800x/loom-node:'+revision or services['loom-node']['image'] != services['minio-init']['image']:
            raise RuntimeError('Node and bucket initializer must use the same prebuilt commit image')
        print('Real Compose accepts the isolated '+profile+' download profile',flush=True)
    identity_command=['exec','-T','loom-node','node','-e',"console.log(require('node:crypto').createHash('sha256').update(require('node:fs').readFileSync('/app/data/node-identity.json')).digest('hex'))"]
    try:
        print('Building and starting the real production Node, PostgreSQL and attachment storage',flush=True)
        operation(['up','-d','--build','--wait','--wait-timeout','180'])
        identity=operation(identity_command)
        if len(identity)!=64:raise RuntimeError('Persistent identity was not created by the production runtime')
        operation(['exec','-T','loom-node','node','-e',"fetch('http://127.0.0.1:7483/readyz').then(r=>process.exit(r.ok?0:1))"])
        print('Fresh production runtime is ready',flush=True)
        # This is a test-only Compose override; production Compose stays pull-only.
        operation(['build','loom-node','minio-init'])
        images=operation(['images','--format','json'])
        if not images: raise RuntimeError('Built production images are unavailable')
        print('Test-only Node and bucket-initializer image builds completed',flush=True)
        # Simulate the reported retained-volume/missing-config situation.
        missing=home/'deploy/missing.env'
        guard='source "$1"; loom_guard_persistent_install "$2"'
        result=run(['bash','-c',guard,'fixture',str(home/'scripts/linux/install-state.sh'),str(missing)])
        if result.returncode==0 or missing.exists():raise RuntimeError('Retained storage was allowed to generate replacement credentials')
        print('Retained storage with missing configuration is rejected without generating credentials',flush=True)
        # Changing POSTGRES_PASSWORD does not change the password in an existing database.
        values=dict(line.split('=',1) for line in original.decode().splitlines() if '=' in line)
        changed=original.decode().replace(values['POSTGRES_PASSWORD'],secrets.token_hex(32))
        env_path.write_text(changed)
        operation(['up','-d','--no-deps','--force-recreate','loom-node'])
        rejected=False
        for _ in range(30):
            logs=operation(['logs','--no-color','--tail','80','loom-node'])
            if 'password authentication failed' in logs or '28P01' in logs: rejected=True;break
            time.sleep(1)
        if not rejected:raise RuntimeError('Retained PostgreSQL did not reproduce the credential-mismatch failure')
        classification=run(['bash','-c','source "$1"; loom_classify_startup_failure "$2"','fixture',str(home/'scripts/linux/install-state.sh'),logs])
        if 'Restore the original' not in classification.stdout:raise RuntimeError('Credential mismatch did not produce the recovery instruction')
        print('Credential mismatch reproduces startup failure and is diagnosed without resetting credentials',flush=True)
        env_path.write_bytes(original)
        operation(['up','-d','--no-deps','--force-recreate','--wait','--wait-timeout','180','loom-node'])
        if operation(identity_command)!=identity:raise RuntimeError('Persistent Node identity changed across restart/restoration')
        if hashlib.sha256(env_path.read_bytes()).digest()!=hashlib.sha256(original).digest():raise RuntimeError('Saved configuration changed')
        print('Original configuration restores readiness; persistent identity remains byte-identical',flush=True)
    except Exception:
        failure=run(compose+['logs','--no-color','--tail','60','loom-node'])
        text=failure.stdout+failure.stderr
        for line in original.decode().splitlines():
            if '=' in line:
                key,value=line.split('=',1)
                if any(name in key for name in ['PASSWORD','TOKEN','SECRET','ACCESS_KEY']) and value:
                    text=text.replace(value,'[redacted]')
        text=re.sub(r'postgres(?:ql)?://[^\s]+','[database URL]',text)
        text=re.sub(r'\b(?:\d{1,3}\.){3}\d{1,3}\b','[address]',text)
        print(text[-6000:],flush=True)
        raise
    finally:
        result=run(compose+['down','--volumes','--remove-orphans'])
        if result.returncode:raise RuntimeError('Isolated fixture cleanup failed')
