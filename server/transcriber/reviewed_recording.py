"""Load a locally reviewed, time-aligned transcript for one exact audio file."""
from dataclasses import dataclass
import hashlib
import json
import math
import re


@dataclass(frozen=True)
class Line:
    start: float
    text: str | None


@dataclass(frozen=True)
class ReviewedRecording:
    lines: list[Line]

    @classmethod
    def load(cls, path, audio_digest):
        data = json.loads(path.read_text(encoding='utf-8-sig'))
        if not isinstance(data, dict):
            raise ValueError('Expected a reviewed recording object.')
        for field in ('artist', 'performance', 'source'):
            if not isinstance(data.get(field), str) or not data[field].strip():
                raise ValueError(f'Missing recording provenance: {field}.')
        digest = data.get('audio_sha256')
        if not isinstance(digest, str) or not re.fullmatch('[a-f0-9]{64}', digest):
            raise ValueError('Expected a lowercase SHA-256 recording digest.')
        if digest != audio_digest:
            raise ValueError('Reviewed transcript belongs to a different audio file.')
        raw_lines = data.get('lines')
        if not isinstance(raw_lines, list) or not raw_lines:
            raise ValueError('Expected at least one reviewed line.')
        lines = []
        for raw in raw_lines:
            if not isinstance(raw, dict):
                raise ValueError('Expected a time-aligned line object.')
            start = raw.get('start_seconds')
            if type(start) not in (int, float) or not 0 <= start < math.inf:
                raise ValueError('Expected a finite, nonnegative start time.')
            if lines and start <= lines[-1].start:
                raise ValueError('Line starts must be strictly increasing.')
            text = raw.get('text')
            if 'text' not in raw or (text is not None and
                                      (not isinstance(text, str) or not text.strip())):
                raise ValueError('Use nonempty text or null for an uncertain line.')
            lines.append(Line(float(start), text))
        return cls(lines)


def recording_digest(audio):
    with audio.open('rb') as file:
        return hashlib.file_digest(file, 'sha256').hexdigest()
