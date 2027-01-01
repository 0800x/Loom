"""Check the APK runtime and each embedded Web speech pack before RC publication."""
import hashlib
import json
from pathlib import Path
import tarfile
import zipfile


def digest(stream):
    return hashlib.file_digest(stream, 'sha256').hexdigest()


def check_bundle(path, pins):
    with (zipfile.ZipFile(path) if path.suffix == '.zip' else tarfile.open(path, 'r:gz')) as archive:
        if isinstance(archive, zipfile.ZipFile):
            names, read = archive.namelist(), archive.open
        else:
            names, read = archive.getnames(), archive.extractfile
        for filename, (_, expected) in pins.items():
            matches = [n for n in names if n.endswith('/web/dist/speech/' + filename)
                       or n == 'web/dist/speech/' + filename]
            if len(matches) != 1:
                raise ValueError(f'{path.name} expected one {filename}, found {len(matches)}')
            with read(matches[0]) as stream:
                if digest(stream) != expected:
                    raise ValueError(f'{path.name} invalid {filename}')
    print('Verified all speech assets in', path.name)


def main():
    version = json.loads(Path('release/version.json').read_text())['version']
    pins = json.loads(Path('services/loom_server/web/src/speech/assets.json').read_text())
    if set(pins) != {'asr.wasm', 'silero_vad.onnx.gz', 'en-fa.tzf.gz'}:
        raise ValueError('Review speech asset set before publishing')
    script = Path('apps/loom/android/app/src/main/assets/tinyasr.js').read_bytes()
    root = Path('preview-assets')
    for abi in ('arm64-v8a', 'armeabi-v7a', 'x86_64'):
        apk = root / f'Loom-{version}-{abi}.apk'
        with zipfile.ZipFile(apk) as archive:
            if archive.read('assets/tinyasr.js') != script:
                raise ValueError('Unexpected Android speech runtime in ' + apk.name)
        print('Verified Android runtime in', apk.name)
    for arch in ('amd64', 'arm64'):
        for suffix in ('easy.tar.gz', 'offline.zip', 'source-bundle.tar.gz'):
            check_bundle(root / f'Loom-{version}-node-linux-{arch}-{suffix}', pins)
    check_bundle(root / f'Loom-{version}-node-windows-amd64-source-bundle.zip', pins)


if __name__ == '__main__':
    main()
