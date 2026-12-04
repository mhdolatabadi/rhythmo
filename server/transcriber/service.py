"""Private audio-to-text worker. Audio stays on this server and is removed after processing."""
import hmac
import json
import math
import os
import tempfile
import sys
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Lock

MAX_BYTES = 200 * 1024 * 1024
MAX_SECONDS = 2 * 60 * 60
MAX_PLAIN_BYTES = 512 * 1024
MAX_SYNCED_BYTES = 1024 * 1024
BUNDLED_MODELS = '/opt/whisper'
DEFAULT_MODEL = 'large-v3-turbo'


def recognize(model, path, language):
    return model.transcribe(
        path, language=None if language == 'auto' else language,
        beam_size=5, condition_on_previous_text=False, vad_filter=False,
    )


def model_source(name, bundled=BUNDLED_MODELS):
    """The model baked into the image when it matches, so the server needs no download."""
    path = os.path.join(bundled, name)
    if os.path.isfile(os.path.join(path, 'model.bin')):
        return path
    return name


def transcript(segments):
    plain, synced = [], []
    plain_bytes, synced_bytes = 0, 0
    for segment in segments:
        text = ' '.join(segment.text.split())
        if not text or not math.isfinite(segment.start) or segment.start < 0:
            continue
        ticks = round(segment.start * 100)
        minutes, remainder = divmod(ticks, 6000)
        seconds, centiseconds = divmod(remainder, 100)
        timed = f'[{minutes:02d}:{seconds:02d}.{centiseconds:02d}]{text}'
        # Incremental byte counts avoid quadratic joins for long lectures.
        plain_bytes += len(text.encode()) + (1 if plain else 0)
        synced_bytes += len(timed.encode()) + (1 if synced else 0)
        if plain_bytes > MAX_PLAIN_BYTES or synced_bytes > MAX_SYNCED_BYTES:
            raise ValueError('transcript too large')
        plain.append(text)
        synced.append(timed)
    if not plain:
        raise ValueError('no speech')
    return {'plain': '\n'.join(plain), 'synced': '\n'.join(synced)}


def make_handler(model, token):
    # One inference at a time fits the server's CPU and memory budget.
    # Other threads can still answer /health while Whisper works for minutes.
    inference_lock = Lock()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass  # Never log headers or audio contents.

        def reply(self, status, body):
            payload = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(payload)))
            self.send_header('Connection', 'close')
            self.end_headers()
            self.wfile.write(payload)

        def do_GET(self):
            if self.path != '/health':
                self.reply(404, {'error': 'not_found'})
            elif not hmac.compare_digest(self.headers.get('Authorization', ''), 'Bearer ' + token):
                self.reply(401, {'error': 'unauthorized'})
            else:
                self.reply(200, {'status': 'ready'})

        def do_POST(self):
            self.connection.settimeout(60)
            if self.path not in ('/transcribe', '/self-test'):
                self.reply(404, {'error': 'not_found'})
                return
            if not hmac.compare_digest(self.headers.get('Authorization', ''), 'Bearer ' + token):
                self.reply(401, {'error': 'unauthorized'})
                return
            if self.path == '/self-test':
                # Runs actual inference on a tiny synthetic WAV. Unlike the
                # readiness endpoint, this detects broken model decoding,
                # low-memory conditions and inference initialization errors.
                try:
                    with tempfile.NamedTemporaryFile() as audio:
                        with wave.open(audio, 'wb') as wav:
                            wav.setnchannels(1)
                            wav.setsampwidth(2)
                            wav.setframerate(16000)
                            wav.writeframes(bytes(16000))
                        audio.flush()
                        with inference_lock:
                            segments, _ = model.transcribe(
                                audio.name, language='fa', beam_size=1,
                                condition_on_previous_text=False, vad_filter=False,
                            )
                            # Decoding/model calls can be lazy: consume them.
                            for _ in segments:
                                pass
                    self.reply(200, {'status': 'inference_ok'})
                except Exception as error:
                    print(f'transcription self-test failed: {type(error).__name__}',
                          file=sys.stderr, flush=True)
                    self.reply(503, {'error': 'inference_unavailable'})
                return
            requested_language = self.headers.get('X-Transcription-Language')
            if requested_language is not None and requested_language not in {'auto', 'fa', 'ar'}:
                self.reply(400, {'error': 'invalid_language'})
                return
            try:
                size = int(self.headers.get('Content-Length', '0'))
            except ValueError:
                size = 0
            if not 0 < size <= MAX_BYTES:
                self.reply(413, {'error': 'invalid_size'})
                return
            try:
                with tempfile.NamedTemporaryFile() as audio:
                    remaining = size
                    while remaining:
                        chunk = self.rfile.read(min(remaining, 1024 * 1024))
                        if not chunk:
                            raise ValueError('incomplete audio')
                        audio.write(chunk)
                        remaining -= len(chunk)
                    audio.flush()
                    language = requested_language or os.getenv('TRANSCRIPTION_LANGUAGE', 'auto')
                    with inference_lock:
                        segments, info = recognize(model, audio.name, language)
                        if info.duration > MAX_SECONDS:
                            self.reply(413, {'error': 'audio_too_long'})
                            return
                        result = transcript(segments)
                self.reply(200, result)
            except (BrokenPipeError, ConnectionResetError):
                pass
            except Exception as error:
                # No raw audio, recognized text or authorization header in
                # logs. The exception type is enough to separate decode,
                # allocation and inference errors during an outage.
                print(f'transcription inference failed: {type(error).__name__}',
                      file=sys.stderr, flush=True)
                self.reply(422, {'error': 'transcription_failed'})

    return Handler


if __name__ == '__main__':
    from faster_whisper import WhisperModel
    secret = os.environ['TRANSCRIPTION_TOKEN']
    if len(secret) < 32:
        raise ValueError('TRANSCRIPTION_TOKEN must contain at least 32 characters')
    configured_model = os.getenv('TRANSCRIPTION_MODEL', DEFAULT_MODEL)
    model_location = model_source(configured_model)
    if configured_model == DEFAULT_MODEL and model_location == configured_model:
        raise RuntimeError('Bundled transcription model is missing from image')
    model = WhisperModel(model_location,
                         device='cpu', compute_type='int8',
                         cpu_threads=int(os.getenv('TRANSCRIPTION_THREADS', '2')),
                         download_root='/models')
    ThreadingHTTPServer(('0.0.0.0', 8090), make_handler(model, secret)).serve_forever()
