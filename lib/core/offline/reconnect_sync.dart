/// Refreshes the device's offline view after the connection comes back.
class ReconnectSync {
  ReconnectSync({
    required Future<void> Function() revalidate,
    required Future<void> Function() flush,
    required void Function() refresh,
  })  : _revalidate = revalidate,
        _flush = flush,
        _refresh = refresh;

  final Future<void> Function() _revalidate;
  final Future<void> Function() _flush;
  final void Function() _refresh;
  bool _wasOnline = true;

  Future<void> networkChanged(bool online) async {
    final reconnected = online && !_wasOnline;
    _wasOnline = online;
    if (!reconnected) return;

    await _revalidate();
    // Refresh after the server has received queued edits.
    await _flush();
    _refresh();
  }
}
