"""Opt-in Linux preview updates from the fixed Loom publisher."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import ssl
import stat as filemode
import sys
import tempfile
import shutil
import time
import http.client
import urllib.request
import urllib.error
import zipfile

API = 'https://api.github.com/repos/0800x/Loom'
POLICY = Path('/etc/loom/update-policy')
TRACK = Path('/etc/loom/preview-updates')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def version(value):
    require(re.fullmatch(r'[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}', value), 'Invalid version')
    return tuple(map(int, value.split('.')))


def select(releases, arch):
    found = []
    for item in releases:
        match = re.fullmatch(r'preview-([0-9]+\.[0-9]+\.[0-9]+)-([0-9a-f]{12})', item['tag_name'])
        if not item['prerelease']:
            match = re.fullmatch(r'v([0-9]+[.][0-9]+[.][0-9]+)', item['tag_name'])
        if not match or item['draft']:
            continue
        assets = [a for a in item['assets'] if re.fullmatch(
            r'Loom-Node-[0-9.]+-Manager-[0-9.]+-linux-' + arch + r'\.zip', a['name'])]
        if len(assets) == 1:
            found.append((version(match[1]), item['tag_name'], assets[0]))
    require(found, 'No matching Loom Linux preview in recent releases')
    return max(found, key=lambda x: x[0])


class HttpsRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        require(newurl.startswith('https://'), 'Expected HTTPS redirect')
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def open_https(req):
    require(req.type == 'https', 'Expected HTTPS')
    return urllib.request.build_opener(HttpsRedirect()).open(req, timeout=60)


def fetch(url, limit):
    req = urllib.request.Request(url, headers={'User-Agent': 'Loom-Node-Update'})
    with open_https(req) as response:
        require(response.url.startswith('https://'), 'Expected HTTPS')
        data = response.read(limit + 1)
        require(len(data) <= limit, 'Oversized response')
        return data


MAX_ARCHIVE = 320 << 20


def progress(stage, message, *values):
    if os.getenv('LOOM_UPDATE_PROGRESS') == '1':
        print('LOOM_PROGRESS', stage, *values, flush=True)
    else:
        print(message, flush=True)


def stream_archive(response, out, expected, advertised):
    require(response.url.startswith('https://'), 'Expected HTTPS')
    length = response.headers.get('Content-Length')
    total = int(length) if length is not None else advertised
    require(0 <= total <= MAX_ARCHIVE and (not advertised or total == advertised),
            'Invalid archive size')
    require(shutil.disk_usage(out.name).free >= (total or MAX_ARCHIVE),
            'Insufficient space for update archive')
    digest = hashlib.sha256()
    size = 0
    start = last = time.monotonic()
    while chunk := response.read(256 << 10):
        size += len(chunk)
        require(size <= (total or MAX_ARCHIVE), 'Oversized archive')
        digest.update(chunk)
        out.write(chunk)
        now = time.monotonic()
        if now - last >= 0.5 or size == total:
            rate = int(size / max(0.001, now - start))
            detail = f'{size / 2**20:.1f} MiB at {rate / 2**20:.2f} MiB/s'
            if total and rate:
                detail += f' ({size * 100 // total}%, ETA {(total-size+rate-1)//rate}s)'
            progress('bytes', detail, size, total, rate)
            last = now
    if not size or (total and size != total):
        raise http.client.IncompleteRead(b'', total - size)
    require(digest.hexdigest() == expected, 'Unexpected archive SHA256')


def download_archive(url, archive, expected, advertised=0):
    req = urllib.request.Request(url, headers={'User-Agent': 'Loom-Node-Update'})
    require(type(advertised) is int and 0 <= advertised <= MAX_ARCHIVE, 'Invalid archive size')
    progress('start', 'Downloading update...')
    for attempt in range(3):
        try:
            with open_https(req) as response:
                out = archive.open('xb')
                try:
                    with out:
                        stream_archive(response, out, expected, advertised)
                except Exception:
                    archive.unlink(missing_ok=True)
                    raise
            break
        except (urllib.error.URLError, TimeoutError, ConnectionError, http.client.IncompleteRead) as error:
            if isinstance(getattr(error, 'reason', None), ssl.SSLCertVerificationError):
                raise
            if isinstance(error, urllib.error.HTTPError) and error.code not in (408, 429, 500, 502, 503, 504):
                raise
            if attempt == 2:
                raise
            progress('retry', 'Interrupted download. Retrying...')
            time.sleep(2 ** attempt)
    progress('verified', 'Archive verified. Checking installation...')


def verify(data, expected):
    require(hashlib.sha256(data).hexdigest() == expected, 'Unexpected archive SHA256')


def latest_preview(arch):
    try:
        return select(json.loads(fetch(API+'/releases?per_page=30', 8 << 20)), arch)
    except urllib.error.HTTPError as error:
        if error.code not in (403, 429):
            raise
    # Public release metadata remains available when the REST quota is spent.
    # Require the immutable tag pin as well as the release checksum list.
    manifest = json.loads(fetch('https://raw.githubusercontent.com/0800x/Loom/main/release/preview.json', 65536))
    tag = manifest['tag']
    release = manifest['version']
    require(re.fullmatch('[a-f0-9]{40}', manifest['revision']) and
            tag in ('v'+release, 'preview-'+release+'-'+manifest['revision'][:12]), 'Inconsistent preview metadata')
    latest = version(release)
    names = [name for name in manifest['upgradeArchives'] if re.fullmatch(
        r'Loom-Node-[0-9.]+-Manager-[0-9.]+-linux-' + arch + r'\.zip', name)]
    require(len(names) == 1, 'Expected one platform archive')
    sums = fetch(f'https://github.com/0800x/Loom/releases/download/{tag}/SHA256SUMS', 65536)
    matches = [line[:64] for line in sums.decode().splitlines() if line[64:] == '  '+names[0]]
    require(len(matches) == 1, 'Missing release checksum')
    return latest, tag, {'name': names[0], 'digest': 'sha256:'+matches[0]}


def parse_local_proxy(value):
    match = re.fullmatch(r'http://127[.]0[.]0[.]1:([1-9][0-9]{0,4})\n?', value)
    require(match and int(match[1]) <= 65535, 'Invalid loopback update proxy')
    return value.rstrip('\n')


def configure_proxy(path):
    try:
        info = path.lstat()
    except FileNotFoundError:
        return
    require(filemode.S_ISREG(info.st_mode) and info.st_uid == 0 and
            not info.st_mode & 0o077 and info.st_size <= 64,
            'Unsafe update proxy configuration')
    os.environ['https_proxy'] = parse_local_proxy(path.read_bytes().decode('ascii'))


def main(mode, expected_tag=None):
    require(os.geteuid() == 0 and mode in ('check', 'install'), 'Use loom update [--check]')
    for file in (POLICY.parent, POLICY, TRACK):
        stat = file.lstat()
        require(not file.is_symlink() and stat.st_uid == 0 and not stat.st_mode & 0o022,
                'Unsafe preview policy')
    require(POLICY.read_text().strip() == 'publisher', 'Manual approval policy retained')
    configure_proxy(POLICY.parent / 'update-proxy')
    arch = {'x86_64': 'amd64', 'aarch64': 'arm64'}.get(platform.machine())
    require(arch, 'Unsupported Linux architecture')
    installed = version(TRACK.read_text().strip())
    latest, tag, asset = latest_preview(arch)
    require(expected_tag is None or tag == expected_tag, 'Release changed. Refresh before installing.')
    if latest <= installed:
        print('No newer Linux preview available')
        return
    name = asset['name']
    digest = asset.get('digest') or ''
    require(re.fullmatch('sha256:[a-f0-9]{64}', digest), 'Missing GitHub archive digest')
    release = tag[1:] if tag.startswith('v') else tag.split('-')[1]
    pins = fetch(f'https://raw.githubusercontent.com/0800x/Loom/{tag}/release/{release}-SHA256SUMS.txt', 65536)
    require(f'{digest[7:]}  {name}' in pins.decode().splitlines(), 'Archive disagrees with publisher pin')
    print(f'Available {tag} • {name}', flush=True)
    if mode == 'check':
        return
    with tempfile.TemporaryDirectory(dir='/var/tmp') as folder:
        root = Path(folder)
        archive = root / 'update.zip'
        download_archive(f'https://github.com/0800x/Loom/releases/download/{tag}/{name}', archive, digest[7:], asset.get('size', 0))
        with zipfile.ZipFile(archive) as bundle:
            names = bundle.namelist()
            require(len(set(names)) == len(names) and all(re.fullmatch('[a-zA-Z0-9_.-]+', n)
                    and n not in ('.','..','update.zip') for n in names), 'Unexpected archive layout')
            extracted = sum(i.file_size for i in bundle.infolist())
            require(extracted <= 640 << 20, 'Oversized archive')
            require(shutil.disk_usage(root).free >= extracted, 'Insufficient space to extract update')
            bundle.extractall(root)
        revision = (root/'revision.txt').read_text().strip()
        require(re.fullmatch('[0-9a-f]{40}', revision) and (
                revision == json.loads(fetch(f'https://raw.githubusercontent.com/0800x/Loom/{tag}/release/preview.json', 65536))['revision']
                if tag.startswith('v') else tag.endswith('-'+revision[:12]))
                and (root/'version.txt').read_text().strip() == release, 'Package revision mismatch')
        for action in ('--check', '--install'):
            progress(action[2:], 'Checking installation...' if action == '--check' else 'Installing update...')
            subprocess.run(['/bin/bash', 'node-candidate.sh', action], cwd=root, check=True)


if __name__ == '__main__':
    os.umask(0o077)
    try:
        with open('/run/lock/loom-node-update.lock', 'a') as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                progress('locked', 'Another Loom update is running. Wait for it to finish.')
                sys.exit(1)
            main(sys.argv[1], sys.argv[2] if len(sys.argv)>2 else None)
    except (OSError, http.client.HTTPException, ValueError, KeyError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        sys.exit(f'Loom update failed: {exc}')
