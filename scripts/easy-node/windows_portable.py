"""One private-folder Windows distribution, built from the installer payload."""
from pathlib import Path
import zipfile

REQUIRED = {
    'LoomManager.exe', 'node.exe', 'issue.exe', 'easy.mjs',
    'web/dist/index.html', 'src/bootstrap/server.ts', 'package.json',
    'package-lock.json', '.loom-build-commit', 'NODE-LICENSE.txt',
    'node_modules/ws/package.json',
}
PORTABLE = """Loom Home Node for Windows

Extract the entire archive into a private, writable folder on a local disk.
Open LoomManager.exe to start and manage this Node. No installation, Docker or
additional Node runtime is required. Keep this file beside LoomManager.exe.
The installed edition keeps its existing data in %LOCALAPPDATA%\\LoomNodeData.
This portable edition keeps address, certificates, database and attachments in
LoomNodeData beside the executable. It never imports installed data automatically.

Use Stop before moving or updating the directory. Back up LoomNodeData and move
it as a unit into the new portable folder. Keep the same private LAN address.
Never share a used portable folder or its private keys. Only share Loom-public.pem
with clients and verify the fingerprint separately.
"""


def package_windows(bundle: Path, destination: Path):
    paths = {}
    for path in bundle.rglob('*'):
        relative = path.relative_to(bundle)
        if path.is_symlink() or relative.parts[0].lower() in {
                'loomnodedata', 'data', 'tls', 'portable.txt', 'address.txt'}:
            raise ValueError(f'Unexpected runtime data or link: {relative}')
        if path.is_file():
            paths[relative.as_posix()] = path
    missing = REQUIRED - paths.keys()
    if missing:
        raise ValueError(f'Incomplete Windows Node: {sorted(missing)}')
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as archive:
        for name, path in sorted(paths.items()):
            archive.write(path, name)
        archive.writestr('PORTABLE.txt', PORTABLE)
