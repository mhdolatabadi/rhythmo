from contextlib import redirect_stdout
from io import StringIO
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

from evaluate import main, score


class EvaluationScoreTest(unittest.TestCase):
    def test_ignores_punctuation_and_vocalization(self):
        self.assertEqual(score('يَا حسين، سلام!', 'يا حسين سلام'),
                         {'wer': 0, 'cer': 0})

    def test_counts_deletions_insertions_and_substitutions(self):
        self.assertEqual(score('ab cd', 'ax cd ef'), {'wer': 1, 'cer': 0.75})
        self.assertEqual(score('يا حسين', ''), {'wer': 1, 'cer': 1})

    def test_rejects_empty_reference(self):
        with self.assertRaises(ValueError):
            score('!', 'سلام')

    def test_cli_compares_local_models_without_printing_reference(self):
        model = Mock()
        model.transcribe.side_effect = lambda *_args, **_kwargs: (
            iter([SimpleNamespace(start=2, text='سلام')]),
            SimpleNamespace(language='ar', duration=4),
        )
        whisper = Mock(return_value=model)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            audio, reference = root / 'sample.wav', root / 'reference.txt'
            audio.touch()
            reference.write_text('سلام', encoding='utf-8')
            args = ['evaluate.py', str(audio), str(reference)]
            for name in ('large-v3-turbo', 'large-v3'):
                directory = root / name
                directory.mkdir()
                for filename in ('model.bin', 'tokenizer.json', 'config.json'):
                    (directory / filename).touch()
                args.extend(['--model', str(directory)])
            output = StringIO()
            with patch('sys.argv', args), redirect_stdout(output), patch.dict(
                'sys.modules', {'faster_whisper': SimpleNamespace(WhisperModel=whisper)},
            ):
                main()
        results = [json.loads(line) for line in output.getvalue().splitlines()]
        self.assertEqual(len(results), 6)
        self.assertEqual([call.kwargs['language'] for call in model.transcribe.call_args_list],
                         [None, 'fa', 'ar'] * 2)
        self.assertTrue(all(call.kwargs['local_files_only'] for call in whisper.call_args_list))
        self.assertTrue(all(row['wer'] == row['cer'] == 0 for row in results))
        self.assertNotIn('سلام', output.getvalue())
