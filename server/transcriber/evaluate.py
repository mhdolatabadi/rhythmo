"""Compare local Whisper models with a reviewed UTF-8 reference recording."""
import argparse
import json
from pathlib import Path
from time import perf_counter
import unicodedata

from service import recognize, transcript


def normalize(text):
    # Ignore punctuation and vocalization. Keep spelling, including Arabic
    # and Persian letter variants, so differences remain visible in scores.
    text = ''.join(
        '' if char == 'ـ' or unicodedata.category(char).startswith('M')
        else ' ' if char == '\u200c' or unicodedata.category(char).startswith('P')
        else char
        for char in unicodedata.normalize('NFKC', text).casefold()
    )
    return ' '.join(text.split())


def edit_distance(reference, prediction):
    row = list(range(len(prediction) + 1))
    for index, expected in enumerate(reference, 1):
        next_row = [index]
        for col, observed in enumerate(prediction, 1):
            next_row.append(min(row[col] + 1, next_row[-1] + 1,
                                row[col - 1] + (expected != observed)))
        row = next_row
    return row[-1]


def score(reference, prediction):
    reference, prediction = normalize(reference), normalize(prediction)
    if not reference:
        raise ValueError('Reference text is empty after normalization.')
    words = reference.split()
    chars = reference.replace(' ', '')
    return {
        'wer': edit_distance(words, prediction.split()) / len(words),
        'cer': edit_distance(chars, prediction.replace(' ', '')) / len(chars),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('audio', type=Path)
    parser.add_argument('reference', type=Path)
    parser.add_argument('--model', type=Path, action='append', required=True,
                        help='Local CTranslate2 model directory. Repeat to compare models.')
    parser.add_argument('--language', choices=['auto', 'fa', 'ar'], action='append')
    parser.add_argument('--threads', type=int, default=2)
    args = parser.parse_args()
    if args.threads < 1:
        parser.error('--threads must be positive')
    if not args.audio.is_file() or not args.reference.is_file():
        parser.error('audio and reference must be local files')
    for directory in args.model:
        missing = [name for name in ('model.bin', 'tokenizer.json', 'config.json')
                   if not (directory / name).is_file()]
        if missing:
            parser.error(f'{directory}: missing {", ".join(missing)}')
    reference = args.reference.read_text(encoding='utf-8-sig')
    if not normalize(reference):
        parser.error('reference text is empty after normalization')

    from faster_whisper import WhisperModel

    for directory in args.model:
        start = perf_counter()
        model = WhisperModel(str(directory.resolve()), device='cpu', compute_type='int8',
                             cpu_threads=args.threads, local_files_only=True)
        load_seconds = perf_counter() - start
        for language in args.language or ['auto', 'fa', 'ar']:
            start = perf_counter()
            segments, info = recognize(model, str(args.audio), language)
            segments = list(segments)
            seconds = perf_counter() - start
            # A hypothesis with no text should score as all deletions.
            result = transcript(segments)['plain'] if any(s.text.strip() for s in segments) else ''
            print(json.dumps({
                'model': directory.resolve().name,
                'requested_language': language,
                'detected_language': info.language,
                'audio_seconds': info.duration,
                'load_seconds': load_seconds,
                'transcription_seconds': seconds,
                **score(reference, result),
            }), flush=True)
        del model


if __name__ == '__main__':
    main()
