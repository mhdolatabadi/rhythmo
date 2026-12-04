import unittest
from unittest.mock import patch
from types import SimpleNamespace
import json
from service import transcript, make_handler, model_source, DEFAULT_MODEL
from http.client import HTTPConnection
from http.server import HTTPServer, ThreadingHTTPServer
from threading import Event, Thread
import os
import tempfile

class TranscriptTest(unittest.TestCase):
    def test_persian_timing_and_multiline_cleanup(self):
        result = transcript([SimpleNamespace(start=61.25, text=' یا حسین\n سلام '),
                             SimpleNamespace(start=0, text=' ')])
        self.assertEqual(result['plain'], 'یا حسین سلام')
        self.assertEqual(result['synced'], '[01:01.25]یا حسین سلام')

    def test_long_lecture_text_is_not_rejected_at_64_kib(self):
        result = transcript([SimpleNamespace(start=0, text='ا' * 40000)])
        self.assertEqual(result['plain'], 'ا' * 40000)

    def test_empty_and_oversized_results(self):
        for segments in ([], [SimpleNamespace(start=0, text='ا' * 300000)]):
            with self.assertRaises(ValueError):
                transcript(segments)

class ModelSourceTest(unittest.TestCase):
    def test_prefers_bundled_model_and_falls_back_to_download(self):
        with tempfile.TemporaryDirectory() as bundled:
            os.makedirs(os.path.join(bundled, 'small'))
            self.assertEqual(model_source('small', bundled), 'small')
            open(os.path.join(bundled, 'small', 'model.bin'), 'wb').close()
            self.assertEqual(model_source('small', bundled), os.path.join(bundled, 'small'))
            self.assertEqual(model_source('medium', bundled), 'medium')

    def test_image_bundles_the_default_model(self):
        here = os.path.dirname(os.path.abspath(__file__))
        with open(os.path.join(here, 'Dockerfile')) as dockerfile:
            self.assertIn(f'ARG WHISPER_MODEL={DEFAULT_MODEL}\n', dockerfile.read())
        with open(os.path.join(here, '..', '..', 'deploy', 'compose.yaml')) as compose:
            config = compose.read()
            self.assertIn(f'TRANSCRIPTION_MODEL:-{DEFAULT_MODEL}}}', config)
            self.assertIn('TRANSCRIPTION_LANGUAGE:-auto}', config)

class PrivateServiceTest(unittest.TestCase):
    def test_health_responds_while_model_is_busy(self):
        started, release = Event(), Event()

        class SlowModel:
            def transcribe(self, _path, **_):
                started.set()
                if not release.wait(timeout=5):
                    raise TimeoutError('test model never released')
                return [SimpleNamespace(start=0, text='سلام')], SimpleNamespace(duration=1)

        server = ThreadingHTTPServer(('127.0.0.1', 0),
                                     make_handler(SlowModel(), 's' * 32))
        serve = Thread(target=server.serve_forever, daemon=True)
        serve.start()
        response = []

        def post():
            connection = HTTPConnection(*server.server_address, timeout=5)
            connection.request('POST', '/transcribe', b'audio', headers={
                'Authorization': 'Bearer ' + 's' * 32})
            message = connection.getresponse()
            response.append(message.status)
            message.read()
            connection.close()

        job = Thread(target=post, daemon=True)
        try:
            job.start()
            self.assertTrue(started.wait(timeout=2))
            health = HTTPConnection(*server.server_address, timeout=1)
            health.request('GET', '/health', headers={
                'Authorization': 'Bearer ' + 's' * 32})
            result = health.getresponse()
            self.assertEqual(result.status, 200)
            result.read()
            health.close()
        finally:
            release.set()
            job.join(timeout=6)
            server.shutdown()
            server.server_close()
            serve.join(timeout=3)
        self.assertEqual(response, [200])


    def test_authentication_temporary_audio_and_health(self):
        class Model:
            path = None
            def transcribe(self, path, **options):
                self.path = path
                with open(path, 'rb') as audio:
                    self.assert_audio = audio.read()
                self.language = options['language']
                return [SimpleNamespace(start=2.5, text='یا حسین')], SimpleNamespace(duration=10)
        model = Model()
        server = HTTPServer(('127.0.0.1', 0), make_handler(model, 'x' * 32))
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            def call(method, path, token='', body=None, language=None):
                conn = HTTPConnection(*server.server_address, timeout=2)
                headers = {'Authorization': token}
                if language is not None:
                    headers['X-Transcription-Language'] = language
                conn.request(method, path, body=body, headers=headers)
                response = conn.getresponse()
                status, data = response.status, response.read()
                conn.close()
                return status, data
            self.assertEqual(call('POST', '/transcribe', body=b'audio')[0], 401)
            self.assertEqual(call('POST', '/self-test')[0], 401)
            self.assertIsNone(model.path)
            self.assertEqual(call('GET', '/health', 'Bearer ' + 'x' * 32)[0], 200)
            status, body = call('POST', '/self-test', 'Bearer ' + 'x' * 32)
            self.assertEqual(status, 200)
            self.assertIn(b'inference_ok', body)
            self.assertTrue(model.assert_audio.startswith(b'RIFF'))
            for setting, language in [(None, None), ('ar', 'ar'), ('fa', 'fa')]:
                with self.subTest(setting=setting), patch.dict(os.environ):
                    if setting is None:
                        os.environ.pop('TRANSCRIPTION_LANGUAGE', None)
                    else:
                        os.environ['TRANSCRIPTION_LANGUAGE'] = setting
                    status, body = call('POST', '/transcribe', 'Bearer ' + 'x' * 32, b'audio')
                    self.assertEqual(status, 200)
                    self.assertEqual(json.loads(body), {
                        'plain': 'یا حسین', 'synced': '[00:02.50]یا حسین',
                    })
                    self.assertEqual(model.assert_audio, b'audio')
                    self.assertEqual(model.language, language)
                    self.assertFalse(os.path.exists(model.path))
            with patch.dict(os.environ, {'TRANSCRIPTION_LANGUAGE': 'fa'}):
                self.assertEqual(call('POST', '/transcribe', 'Bearer ' + 'x' * 32,
                                      b'audio', 'ar')[0], 200)
                self.assertEqual(model.language, 'ar')
                self.assertEqual(call('POST', '/transcribe', 'Bearer ' + 'x' * 32,
                                      b'audio', 'auto')[0], 200)
                self.assertIsNone(model.language)
                self.assertEqual(call('POST', '/transcribe', 'Bearer ' + 'x' * 32,
                                      b'audio', 'invalid')[0], 400)
        finally:
            server.shutdown()
            server.server_close()
            thread.join()

if __name__ == '__main__':
    unittest.main()
