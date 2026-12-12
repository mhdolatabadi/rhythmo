import 'package:flutter/material.dart';
import 'package:rhythmo/core/offline/offline_playback.dart';
import 'package:rhythmo/features/library/data/track.dart';
import 'package:rhythmo/features/player/application/player_controller.dart';

String? playlistOfflineStatus(BuildContext context, Track track) =>
    switch (OfflinePlaybackScope.maybeOf(context)?.availability(track)) {
      PlaybackAvailability.checking => 'در حال بررسی',
      PlaybackAvailability.needsInternet => 'نیاز به اینترنت',
      _ => null,
    };

/// A row starts at the selected track. Group playback starts at the first
/// available track, or shuffles the available subset.
Future<void> playPlaylist(
  BuildContext context,
  PlayerController player,
  List<Track> tracks, {
  int? selected,
  bool shuffle = false,
}) async {
  if (tracks.isEmpty) return;
  final offline = OfflinePlaybackScope.maybeOf(context);
  final playable =
      offline?.offline == true ? await offline!.playableTracks(tracks) : tracks;
  if (!context.mounted) return;
  final start = selected == null || identical(playable, tracks)
      ? selected ?? 0
      : playable.indexWhere((track) => identical(track, tracks[selected]));
  if (playable.isEmpty || start < 0) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(selected == null
            ? 'آهنگی برای پخش بدون اینترنت آماده نیست. اینترنت را وصل کن.'
            : offlineUnavailableMessage),
      ));
    return;
  }
  if (shuffle) {
    await player.playShuffled(playable);
  } else if (selected == null) {
    await player.playFrom(playable, start);
  } else {
    await player.playTapped(playable, start);
  }
}
