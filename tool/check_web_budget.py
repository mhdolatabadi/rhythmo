"""Check compressed release assets independently of host or network speed."""
import argparse
import gzip
from pathlib import Path


# Headroom above the measured baseline in docs/design/ui-quality.md.
BUDGETS = {
    'main.dart.js': 1_475_000,
    'flutter_bootstrap.js': 8_000,
    'canvaskit/chromium/canvaskit.wasm': 2_270_000,
    'canvaskit/canvaskit.wasm': 3_210_000,
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('build', nargs='?', default='build/web', type=Path)
    args = parser.parse_args()
    passed = True
    for name, limit in BUDGETS.items():
        path = args.build / name
        if not path.is_file():
            print(f'{name}: missing release asset')
            passed = False
            continue
        data = path.read_bytes()
        compressed = len(gzip.compress(data, compresslevel=9, mtime=0))
        print(f'{name}: {len(data):,} raw, {compressed:,} gzip, budget {limit:,}')
        passed &= compressed <= limit
    return 0 if passed else 1


if __name__ == '__main__':
    raise SystemExit(main())
