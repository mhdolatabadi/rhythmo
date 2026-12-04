"""Compare local Whisper models with a reviewed UTF-8 reference recording."""
import argparse
from collections import Counter
from difflib import SequenceMatcher
import json
import math
from pathlib import Path
from time import perf_counter
import unicodedata

from reviewed_recording import Line, ReviewedRecording, recording_digest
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


def reviewed_scores(reference, hypothesis):
    expected = [normalize(line.text or '') for line in reference]
    actual = [normalize(line.text or '') for line in hypothesis]
    # Give timing credit only to unique exact lines in recording order.
    # Repeated choruses still count toward text error rates.
    expected_counts, actual_counts = Counter(expected), Counter(actual)
    matcher = SequenceMatcher(a=expected, b=actual, autojunk=False)
    offsets = [
        abs(reference[block.a + offset].start - hypothesis[block.b + offset].start)
        for block in matcher.get_matching_blocks()
        for offset in range(block.size)
        if expected[block.a + offset]
        and expected_counts[expected[block.a + offset]] == 1
        and actual_counts[actual[block.b + offset]] == 1
    ]
    reviewed_lines = sum(bool(line) for line in expected)
    if not reviewed_lines:
        raise ValueError('Reference has no scoreable text.')
    uncertain = sum(line.text is None for line in reference)
    rates = {'wer': None, 'cer': None}
    if not uncertain:
        rates = score(' '.join(expected), ' '.join(actual))
    return {
        **rates,
        'uncertain_reference_lines': uncertain,
        'timing_matched_lines': len(offsets),
        'timing_reference_lines': reviewed_lines,
        'timing_mean_absolute_seconds': sum(offsets) / len(offsets) if offsets else None,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('audio', type=Path)
    parser.add_argument('reference', type=Path)
    parser.add_argument('--reviewed', action='store_true',
                        help='Require a fingerprinted, time-aligned JSON reference.')
    parser.add_argument('--candidate', type=Path, action='append', default=[],
                        help='Compare a local, manually corrected JSON transcript.')
    parser.add_argument('--model', type=Path, action='append', default=[],
                        help='Local CTranslate2 model directory. Repeat to compare models.')
    parser.add_argument('--language', choices=['auto', 'fa', 'ar'], action='append')
    parser.add_argument('--threads', type=int, default=2)
    args = parser.parse_args()
    if not args.model and not args.candidate:
        parser.error('provide at least one --model or --candidate')
    if args.candidate and not args.reviewed:
        parser.error('--candidate requires --reviewed')
    if args.threads < 1:
        parser.error('--threads must be positive')
    if not args.audio.is_file() or not args.reference.is_file():
        parser.error('audio and reference must be local files')
    for directory in args.model:
        missing = [name for name in ('model.bin', 'tokenizer.json', 'config.json')
                   if not (directory / name).is_file()]
        if missing:
            parser.error(f'{directory}: missing {", ".join(missing)}')
    if args.reviewed:
        try:
            digest = recording_digest(args.audio)
            reviewed = ReviewedRecording.load(args.reference, digest)
            # Verify every input before printing any comparison results.
            candidates = [(path, ReviewedRecording.load(path, digest)) for path in args.candidate]
            comparisons = [
                (path, reviewed_scores(reviewed.lines, candidate.lines))
                for path, candidate in candidates
            ]
            if not any(normalize(line.text or '') for line in reviewed.lines):
                raise ValueError('Reference has no scoreable text.')
        except (OSError, ValueError) as error:
            parser.error(str(error))
        for path, comparison in comparisons:
            print(json.dumps({'candidate': path.stem, **comparison}), flush=True)
    else:
        reference = args.reference.read_text(encoding='utf-8-sig')
        if not normalize(reference):
            parser.error('reference text is empty after normalization')

    if not args.model:
        return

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
            if args.reviewed:
                metrics = reviewed_scores(reviewed.lines, [
                    Line(segment.start, segment.text) for segment in segments
                    if segment.text.strip() and math.isfinite(segment.start) and segment.start >= 0
                ])
            else:
                result = transcript(segments)['plain'] if any(s.text.strip() for s in segments) else ''
                metrics = score(reference, result)
            print(json.dumps({
                'model': directory.resolve().name,
                'requested_language': language,
                'detected_language': info.language,
                'audio_seconds': info.duration,
                'load_seconds': load_seconds,
                'transcription_seconds': seconds,
                **metrics,
            }), flush=True)
        del model


if __name__ == '__main__':
    main()
