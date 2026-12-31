import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One spelling for each word a listener reads, in the app, on the public
/// site and in the store graphics. See «Spelling» in DESIGN.md.
void main() {
  final copy = [
    for (final root in ['lib', 'server/internal/httpapi', 'store/tools', 'web'])
      ...Directory(root).listSync(recursive: true).whereType<File>().where(
          (f) => const ['.dart', '.go', '.html', '.js']
              .any((extension) => f.path.endsWith(extension))),
  ];

  void never(String wrong, RegExp pattern) => test('never $wrong', () {
        expect([
          for (final file in copy)
            if (pattern.hasMatch(file.readAsStringSync())) file.path,
        ], isEmpty);
      });

  never('جستجو', RegExp('جستجو'));
  never('همه‌ی', RegExp('ه\u200cی(?![\u0600-\u06ff\u200c])'));
}
