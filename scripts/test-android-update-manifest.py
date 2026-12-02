"""Regression tests for the direct Android release manifest."""

import hashlib
from pathlib import Path
import runpy
import tempfile
import unittest


manifest = runpy.run_path(
    str(Path(__file__).with_name("android-update-manifest.py"))
)["manifest"]


class AndroidUpdateManifestTest(unittest.TestCase):
    def test_includes_versioned_url_and_fingerprint(self):
        data = b"fixture package"
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / "rhythmo-android-direct.apk"
            apk.write_bytes(data)
            self.assertEqual(
                manifest(apk, 25),
                {
                    "versionCode": 25,
                    "versionName": "0.1.25",
                    "apkUrl": "https://github.com/mhdolatabadi/rhythmo/releases/download/v0.1.25/rhythmo-android-direct.apk",
                    "sha256": hashlib.sha256(data).hexdigest(),
                    "sizeBytes": len(data),
                },
            )

    def test_rejects_empty_apk_store_apk_and_invalid_version(self):
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / "rhythmo-android-direct.apk"
            apk.touch()
            with self.assertRaisesRegex(ValueError, "empty"):
                manifest(apk, 25)
            with self.assertRaisesRegex(ValueError, "direct release APK"):
                manifest(apk.with_name("store.apk"), 25)
            with self.assertRaisesRegex(ValueError, "positive"):
                manifest(apk, 0)


if __name__ == "__main__":
    unittest.main()
