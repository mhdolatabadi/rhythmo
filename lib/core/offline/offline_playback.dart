import 'package:flutter/widgets.dart';
import 'package:rhythmo/core/network/network_status.dart';
import 'package:rhythmo/core/quiet_after_dispose.dart';
import 'package:rhythmo/features/library/data/track.dart';

enum PlaybackAvailability { ready, checking, needsInternet }

/// Which songs can play while the server can't be reached (#405): songs on
/// this device, and cloud songs kept whole on it (the Android audio cache,
/// or «ذخیره برای آفلاین» in the browser). Online every song can.
///
/// Rows distinguish pending checks from files confirmed ready to play.
class OfflinePlayback extends ChangeNotifier with QuietAfterDispose {
  OfflinePlayback(
      {required NetworkStatus network,
      required Future<bool> Function(Track track) isCached})
      : _network = network,
        _isCached = isCached {
    _network.addListener(_onNetwork);
  }

  final NetworkStatus _network;
  final Future<bool> Function(Track track) _isCached;

  /// Answers by track ID and tags revision, which names the cached file.
  final _known = <String, bool>{};
  final _checking = <String, Future<bool>>{};
  int _revision = 0;

  bool get offline => !_network.online;

  static String _key(Track track) =>
      '${track.id}.${track.embeddedTags.version ?? 0}';

  bool canPlay(Track track) =>
      availability(track) == PlaybackAvailability.ready;

  PlaybackAvailability availability(Track track) {
    if (!offline || track.isLocal) return PlaybackAvailability.ready;
    final key = _key(track);
    final known = _known[key];
    if (known == null) {
      _pending(track, key);
      return PlaybackAvailability.checking;
    }
    return known
        ? PlaybackAvailability.ready
        : PlaybackAvailability.needsInternet;
  }

  Future<List<Track>> playableTracks(List<Track> tracks) async {
    while (offline) {
      final revision = _revision;
      final results = await Future.wait(tracks.map((track) async {
        if (track.isLocal) return true;
        final key = _key(track);
        return _known[key] ?? await _pending(track, key);
      }));
      if (revision == _revision) {
        return [
          for (final (index, track) in tracks.indexed)
            if (results[index]) track
        ];
      }
    }
    return tracks;
  }

  Future<bool> _pending(Track track, String key) =>
      _checking.putIfAbsent(key, () => _check(track, key, _revision));

  Future<bool> _check(Track track, String key, int revision) async {
    final bool cached = await Future<bool>.sync(() => _isCached(track))
        .onError((_, __) => false);
    if (revision == _revision) {
      _checking.remove(key);
      _known[key] = cached;
      notifyListeners();
    }
    return cached;
  }

  void _onNetwork() {
    // Songs cached while online are checked afresh next time.
    _revision++;
    _known.clear();
    _checking.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _network.removeListener(_onNetwork);
    super.dispose();
  }
}

/// Makes [OfflinePlayback] reachable from track rows.
class OfflinePlaybackScope extends InheritedNotifier<OfflinePlayback> {
  const OfflinePlaybackScope(
      {super.key, required OfflinePlayback playback, required super.child})
      : super(notifier: playback);

  static OfflinePlayback? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<OfflinePlaybackScope>()
      ?.notifier;
}

/// What a listener is told on tapping a song that can't play offline.
const offlineUnavailableMessage =
    'این آهنگ روی دستگاه نیست؛ اینترنت را وصل کن یا وقتی آنلاین شدی برای آفلاین ذخیره‌اش کن.';

const offlineCheckingMessage = 'در حال بررسی فایل روی دستگاه…';
