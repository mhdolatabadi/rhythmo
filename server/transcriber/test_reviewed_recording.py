from contextlib import redirect_stderr, redirect_stdout
import hashlib
from io import StringIO
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from evaluate import main, reviewed_scores
from reviewed_recording import Line, ReviewedRecording


class ReviewedRecordingTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.audio = self.root / 'sample.wav'
        self.audio.write_bytes(b'first performance')
        self.reference = self.root / 'reference.json'
        self.data = {
            'artist': 'Example artist',
            'performance': 'Example performance 3',
            'source': 'Reviewed against the local recording',
            'audio_sha256': hashlib.sha256(self.audio.read_bytes()).hexdigest(),
            'lines': [{'start_seconds': 1, 'text': 'intro'},
                      {'start_seconds': 2, 'text': 'chorus'},
                      {'start_seconds': 3, 'text': 'chorus'}],
        }
        self.write(self.reference)

    def write(self, path, **changes):
        path.write_text(json.dumps({**self.data, **changes}), encoding='utf-8')

    def test_candidate_scores_repeats_and_unique_timing_without_loading_model(self):
        candidate = self.root / 'review-copy.json'
        self.write(candidate, lines=[
            {'start_seconds': 1.25, 'text': 'intro'},
            {'start_seconds': 2, 'text': 'chorus'},
        ])
        args = ['evaluate.py', str(self.audio), str(self.reference),
                '--reviewed', '--candidate', str(candidate)]
        output = StringIO()
        with patch('sys.argv', args), redirect_stdout(output):
            main()
        result = json.loads(output.getvalue())
        self.assertAlmostEqual(result['wer'], 1 / 3)
        self.assertEqual(result['timing_reference_lines'], 3)
        self.assertEqual(result['timing_matched_lines'], 1)
        self.assertEqual(result['timing_mean_absolute_seconds'], .25)
        self.assertNotIn('chorus', output.getvalue())

    def test_rejects_same_title_metadata_on_different_recording(self):
        self.audio.write_bytes(b'another performance with the same artist and title')
        args = ['evaluate.py', str(self.audio), str(self.reference),
                '--reviewed', '--candidate', str(self.reference)]
        with patch('sys.argv', args), redirect_stderr(StringIO()) as errors, self.assertRaises(SystemExit):
            main()
        self.assertIn('different audio file', errors.getvalue())

    def test_requires_provenance_and_ordered_timestamps(self):
        for changes in ({'source': ''}, {'lines': list(reversed(self.data['lines']))}):
            with self.subTest(changes=changes):
                self.write(self.reference, **changes)
                with self.assertRaises(ValueError):
                    ReviewedRecording.load(self.reference, self.data['audio_sha256'])

    def test_unknown_reference_disables_full_text_rates(self):
        result = reviewed_scores([Line(1, 'intro'), Line(2, None)],
                                 [Line(1.5, 'intro'), Line(2, 'unverified')])
        self.assertIsNone(result['wer'])
        self.assertIsNone(result['cer'])
        self.assertEqual(result['uncertain_reference_lines'], 1)
        self.assertEqual(result['timing_mean_absolute_seconds'], .5)
