import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:rhythmo/core/offline/reconnect_sync.dart';

void main() {
  test('only an offline-to-online transition starts a refresh', () async {
    final calls = <String>[];
    final sync = ReconnectSync(
      revalidate: () async {
        calls.add('revalidate');
      },
      flush: () async {
        calls.add('flush');
      },
      refresh: () => calls.add('refresh'),
    );

    await sync.networkChanged(true);
    await sync.networkChanged(false);
    await sync.networkChanged(false);
    expect(calls, isEmpty);

    await sync.networkChanged(true);
    await sync.networkChanged(true);
    expect(calls, ['revalidate', 'flush', 'refresh']);
  });

  test('waits for the session and queued edits before refreshing', () async {
    final session = Completer<void>();
    final sent = Completer<void>();
    final startedSending = Completer<void>();
    var refreshed = false;
    final sync = ReconnectSync(
      revalidate: () => session.future,
      flush: () {
        startedSending.complete();
        return sent.future;
      },
      refresh: () => refreshed = true,
    );

    await sync.networkChanged(false);
    final reconnecting = sync.networkChanged(true);
    await sync.networkChanged(true);
    expect(startedSending.isCompleted, isFalse);

    session.complete();
    await startedSending.future;
    expect(refreshed, isFalse);

    sent.complete();
    await reconnecting;
    expect(refreshed, isTrue);
  });
}
