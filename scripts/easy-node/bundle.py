"""Bundle the host runtime and locked production dependencies, then probe TLS."""
from pathlib import Path
import os
import shutil
import subprocess
import tarfile
import zipfile

root = Path(__file__).resolve().parents[2]
src = root / 'services/loom_server'
out = Path(os.environ['RUNNER_TEMP']) / 'LoomEasy'
win = os.name == 'nt'
suffix = '.exe' if win else ''
node = Path(shutil.which('node')).resolve()
out.mkdir()
if win:
    compiler = Path(os.environ['WINDIR']) / 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    subprocess.run([compiler, '/nologo', '/target:winexe', '/platform:x64', '/codepage:65001',
                    '/reference:System.Windows.Forms.dll', '/reference:System.Drawing.dll',
                    '/out:' + str(out / 'LoomManager.exe'), root / 'scripts/easy-node/Manager.cs'], check=True)
shutil.copytree(src / 'src', out / 'src')
web_dist = src / 'web' / 'dist'
if not (web_dist / 'index.html').is_file():
    raise RuntimeError('Build Loom Web before packaging the offline node')
if web_dist.is_dir():
    shutil.copytree(web_dist, out / 'web' / 'dist')
for path in [src / 'package.json', src / 'package-lock.json', root / 'LICENSE',
             root / 'COPYRIGHT', root / 'THIRD_PARTY_NOTICES.md', root / 'scripts/easy-node/easy.mjs']:
    shutil.copy2(path, out)
(out / '.loom-build-commit').write_text(os.environ['GITHUB_SHA'])
shutil.copy2(node, out / node.name)
license_file = next((p / 'LICENSE' for p in (node.parent, node.parent.parent)
                    if (p / 'LICENSE').is_file()), None)
if license_file:
    shutil.copy2(license_file, out / 'NODE-LICENSE.txt')
else:
    import urllib.request
    version = subprocess.check_output([node, '-v'], text=True).strip()
    with urllib.request.urlopen(f'https://raw.githubusercontent.com/nodejs/node/{version}/LICENSE',timeout=30) as f:
        (out/'NODE-LICENSE.txt').write_bytes(f.read())
subprocess.run(['go', 'build', '-trimpath', '-o', out / ('issue'+suffix),
                root / 'scripts/easy-node/certificate.go'], check=True, env={**os.environ,'CGO_ENABLED':'0'})
subprocess.run([shutil.which('npm'), 'ci', '--ignore-scripts', '--omit=dev',
                '--no-audit', '--no-fund'], cwd=out, check=True)
shutil.rmtree(out/'node_modules/.bin', ignore_errors=True)
subprocess.run([out/node.name, '--experimental-strip-types', out/'easy.mjs','--self-test'],
               cwd=out, timeout=60, check=True)
if win:
    import tempfile
    from windows_portable import package_windows
    portable = root / 'dist' / f"Loom-{os.environ['LOOM_VERSION']}-node-windows-x64-portable.zip"
    package_windows(out, portable)
    # Probe the exact archived payload through its entry point from another
    # working directory. No interactive first-run or user profile is required.
    with tempfile.TemporaryDirectory(dir=os.environ['RUNNER_TEMP']) as check:
        extracted = Path(check) / 'Portable Node'
        with zipfile.ZipFile(portable) as archive:
            archive.extractall(extracted)
        subprocess.run([extracted / 'LoomManager.exe', '--self-test'],
                       cwd=check, timeout=90, check=True)
else:
    shutil.copy2(root/'scripts/easy-node/setup.sh',out/'setup.sh')
    subprocess.run(['bash','setup.sh','--self-test'],cwd=out,check=True,timeout=60)
    with zipfile.ZipFile(root/'dist'/f"Loom-{os.environ['LOOM_VERSION']}-node-linux-{os.environ['ARCH']}-offline.zip",'w',zipfile.ZIP_DEFLATED) as archive:
        for path in out.rglob('*'):
            if path.is_file():
                archive.write(path,path.relative_to(out))
    name = f"Loom-{os.environ['LOOM_VERSION']}-node-linux-{os.environ['ARCH']}-easy.tar.gz"
    with tarfile.open(root/'dist'/name,'w:gz') as archive:
        for path in out.iterdir():
            archive.add(path,arcname=path.name)
