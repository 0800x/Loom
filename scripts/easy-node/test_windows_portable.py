"""Portable archive contract. Archive launch and HTTPS run in the Windows build."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from zipfile import ZipFile

from windows_portable import package_windows, REQUIRED


class WindowsNodeBundle(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.bundle = Path(tmp.name) / 'Loom Home Node'
        self.archive = Path(tmp.name) / 'portable.zip'
        for name in REQUIRED | {'web/dist/assets/app.js', '.loom-build-commit'}:
            file = self.bundle / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(name.encode())

    def test_one_extractable_root_and_separate_installed_mode(self):
        package_windows(self.bundle, self.archive)
        with ZipFile(self.archive) as archive:
            self.assertTrue(REQUIRED.issubset(archive.namelist()))
            self.assertEqual(archive.read('web/dist/assets/app.js'), b'web/dist/assets/app.js')
            self.assertIn(b'LoomManager.exe', archive.read('PORTABLE.txt'))
        self.assertFalse((self.bundle / 'PORTABLE.txt').exists())

    def test_incomplete_runtime_cannot_ship(self):
        (self.bundle / 'issue.exe').unlink()
        with self.assertRaisesRegex(ValueError, 'issue.exe'):
            package_windows(self.bundle, self.archive)

    def test_used_runtime_cannot_ship(self):
        (self.bundle / 'LoomNodeData').mkdir()
        with self.assertRaisesRegex(ValueError, 'LoomNodeData'):
            package_windows(self.bundle, self.archive)

    def test_shortcuts_use_the_integrated_manager_only(self):
        iss = Path(__file__).resolve().parents[2] / 'release/windows-node.iss'
        shortcuts = iss.read_text().split('[Icons]')[1].split('[Run]')[0]
        self.assertIn('{userdesktop}', shortcuts)
        self.assertIn('{userprograms}', shortcuts)
        for link in shortcuts.strip().splitlines():
            self.assertIn('LoomManager.exe', link)
            self.assertIn('WorkingDir: "{app}"', link)


if __name__ == '__main__':
    unittest.main()
