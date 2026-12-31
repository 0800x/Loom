import hashlib
import io
import tempfile
from contextlib import redirect_stdout
from pathlib import Path
import runpy
import unittest
import json
from urllib.error import HTTPError
from unittest.mock import patch, Mock

updater = runpy.run_path(str(Path(__file__).with_name('preview-update.py')))


def release(version, arch='amd64', draft=False):
    return {'tag_name': f'preview-{version}-0123456789ab', 'draft': draft, 'prerelease': True,
            'assets': [{'name': f'Loom-Node-0.10.12-Manager-0.8.10-linux-{arch}.zip'}]}


class PreviewUpdate(unittest.TestCase):
    def test_numeric_version_order_and_channel(self):
        items = [release('0.6.9'), release('0.6.12', draft=True), release('0.6.11', 'arm64'),
                 release('0.6.10'), dict(release('0.6.14'), prerelease=False)]
        self.assertEqual(updater['select'](items, 'amd64')[0], (0, 6, 10))
        self.assertEqual(updater['select'](items, 'arm64')[0], (0, 6, 11))

    def test_no_matching_package(self):
        with self.assertRaises(ValueError):
            updater['select']([release('0.6.10', 'amd64')], 'arm64')

    def test_rate_limit_uses_release_checksum_and_matching_tag(self):
        manifest = {'version':'0.7.1','revision':'a'*40,'tag':'preview-0.7.1-'+'a'*12,
                    'upgradeArchives':['Loom-Node-0.10.17-Manager-0.8.14-linux-amd64.zip']}
        responses = [HTTPError('https://api.github.com',403,'limited',{},None),
                     json.dumps(manifest).encode(),
                     ('b'*64+'  '+manifest['upgradeArchives'][0]).encode()]
        with patch.dict(updater['latest_preview'].__globals__,fetch=Mock(side_effect=responses)):
            latest, tag, asset = updater['latest_preview']('amd64')
            self.assertEqual(latest,(0,7,1))
            self.assertEqual(tag,manifest['tag'])
            self.assertEqual(asset['digest'],'sha256:'+'b'*64)

    def test_archive_must_match(self):
        digest = hashlib.sha256(b'package').hexdigest()
        updater['verify'](b'package', digest)
        with self.assertRaises(ValueError):
            updater['verify'](b'changed', digest)


    def test_stream_retry_and_numeric_progress(self):
        def response(data):
            stream = io.BytesIO(data)
            stream.url = 'https://github.com/test'
            stream.headers = {'Content-Length': '7'}
            return stream

        digest = hashlib.sha256(b'package').hexdigest()
        with tempfile.TemporaryDirectory() as folder, patch(
            'urllib.request.urlopen', side_effect=[response(b'pack'), response(b'package')]
        ) as fetch, patch('time.sleep'), patch.dict('os.environ', LOOM_UPDATE_PROGRESS='1'), redirect_stdout(io.StringIO()) as log:
            target = Path(folder) / 'update.zip'
            updater['download_archive']('https://github.com/test', target, digest, 7)
            self.assertEqual(fetch.call_count, 2)
            self.assertEqual(target.read_bytes(), b'package')
            self.assertIn('LOOM_PROGRESS retry', log.getvalue())
            self.assertIn('LOOM_PROGRESS bytes 7 7 ', log.getvalue())
            self.assertIn('LOOM_PROGRESS verified', log.getvalue())

    def test_invalid_archive_never_replaces_existing_file(self):
        def response(*args, **kwargs):
            stream = io.BytesIO(b'changed')
            stream.url = 'https://github.com/test'
            stream.headers = {}
            return stream

        with tempfile.TemporaryDirectory() as folder, patch(
            'urllib.request.urlopen', side_effect=response
        ) as fetch, redirect_stdout(io.StringIO()):
            target = Path(folder) / 'update.zip'
            with self.assertRaisesRegex(ValueError, 'SHA256'):
                updater['download_archive']('https://github.com/test', target, 'a'*64)
            self.assertFalse(target.exists())
            self.assertEqual(fetch.call_count, 1)
            target.write_bytes(b'old')
            with self.assertRaises(FileExistsError):
                updater['download_archive']('https://github.com/test', target, 'a'*64)
            self.assertEqual(target.read_bytes(), b'old')

    def test_no_space_before_streaming(self):
        response = io.BytesIO(b'package')
        response.url = 'https://github.com/test'
        response.headers = {'Content-Length':'7'}
        with tempfile.TemporaryDirectory() as folder, patch('urllib.request.urlopen', return_value=response), patch(
            'shutil.disk_usage', return_value=Mock(free=6)
        ), redirect_stdout(io.StringIO()):
            target = Path(folder) / 'update.zip'
            with self.assertRaisesRegex(ValueError, 'Insufficient space'):
                updater['download_archive']('https://github.com/test', target, 'a'*64)
            self.assertFalse(target.exists())


if __name__ == '__main__':
    unittest.main()
