import 'package:flutter/material.dart';
import 'package:rhythmo/features/library/application/library_sync_controller.dart';
import 'package:rhythmo/features/library/data/track.dart';

class AudioSharingScope extends InheritedWidget {
  const AudioSharingScope(
      {super.key, required this.sync, required super.child});
  final LibrarySyncController? sync;

  static LibrarySyncController? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AudioSharingScope>()?.sync;

  @override
  bool updateShouldNotify(AudioSharingScope oldWidget) =>
      sync != oldWidget.sync;
}

Future<void> shareAudioFiles(BuildContext context, LibrarySyncController sync,
    List<Track> tracks) async {
  if (sync.sharingAudio || !tracks.every(sync.canShareTrack)) return;
  final messenger = ScaffoldMessenger.of(context);
  final progress = messenger.showSnackBar(const SnackBar(
    content: Text('در حال آماده‌سازی فایل برای اشتراک‌گذاری…'),
    duration: Duration(minutes: 5),
  ));
  var failed = false;
  try {
    await sync.shareAudio(tracks);
  } catch (_) {
    failed = true;
  } finally {
    progress.close();
  }
  if (failed && context.mounted) {
    messenger.showSnackBar(const SnackBar(
      content: Text('اشتراک‌گذاری فایل ممکن نشد. دوباره امتحان کنید.'),
    ));
  }
}
