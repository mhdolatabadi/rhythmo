import 'package:rhythmo/features/library/data/track.dart';

/// Where a library track's file is kept.
enum TrackLocation {
  /// Only in this device's music, not uploaded.
  device,

  /// Only in the account on the server.
  server,

  /// The same file is on the device and on the server.
  synced,
}

/// One row of the unified library: a track and the copies it stands for.
class LibraryEntry {
  const LibraryEntry({this.cloud, this.local})
      : assert(cloud != null || local != null);

  /// The account's copy, when uploaded.
  final Track? cloud;

  /// The copy in this device's music, when present.
  final Track? local;

  TrackLocation get location => switch ((cloud, local)) {
        (_?, _?) => TrackLocation.synced,
        (_?, null) => TrackLocation.server,
        _ => TrackLocation.device,
      };

  /// What the list shows and plays. A synced track keeps the cloud identity
  /// (playlists, editing, deletion), but plays the device file, offline and
  /// without using data.
  Track get track {
    final cloud = this.cloud;
    final local = this.local;
    if (cloud == null) return local!;
    if (local == null) return cloud;
    return cloud.withDeviceCopy(local.sourceUri!, deviceAddedAt: local.addedAt);
  }

  /// An offline edit to the device file is visible without changing the
  /// cloud identity or overwriting its metadata.
  Track trackForDisplay({required bool offline}) {
    final device = local;
    final merged = track;
    if (!offline || cloud == null || device == null || device.version <= 1) {
      return merged;
    }
    return merged.withMetadata(
      title: device.title,
      fileName: device.fileName,
      artist: device.artist,
      album: device.album,
      albumArtist: device.albumArtist,
      composer: device.composer,
      genre: device.genre,
      year: device.year,
      trackNumber: device.trackNumber,
      discNumber: device.discNumber,
      comment: device.comment,
    );
  }
}

/// Merges the account's tracks with the device's music so each file appears
/// once. A device file is the server copy of a track when their sizes match
/// exactly (uploads are never transcoded) and so does their filename, as the
/// server stores it (original display name or legacy storage name), or title.
List<LibraryEntry> mergeLibrary(
  List<Track> cloud,
  List<Track> local, {
  Map<String, String> deviceLinks = const {},
}) {
  final deviceByUri = {
    for (final track in local)
      if (track.sourceUri case final uri?) uri.toString(): track,
  };
  final localFor = <String, Track>{};
  final matched = <Track>{};
  // Reserve known copies first, in case another cloud track looks identical.
  for (final track in cloud) {
    final device = deviceByUri[deviceLinks[track.id]];
    if (device != null && matched.add(device)) localFor[track.id] = device;
  }
  final unmatched = <int, List<Track>>{};
  for (final track in cloud) {
    if (!localFor.containsKey(track.id)) {
      unmatched.putIfAbsent(track.sizeBytes, () => []).add(track);
    }
  }
  final deviceOnly = <Track>[];
  for (final device in local) {
    if (matched.contains(device)) continue;
    final candidates = unmatched[device.sizeBytes];
    final match = candidates?.where((c) => _sameFile(c, device)).firstOrNull;
    if (match == null) {
      deviceOnly.add(device);
    } else {
      candidates!.remove(match);
      localFor[match.id] = device;
    }
  }
  return [
    for (final track in cloud)
      LibraryEntry(cloud: track, local: localFor[track.id]),
    for (final track in deviceOnly) LibraryEntry(local: track),
  ];
}

/// The library's files that are on this device, the ones added to it most
/// recently first, as the list shows them: only those added within [window]
/// of [now]. Files whose date the device doesn't know are left out.
List<Track> recentlyAddedToDevice(
  List<LibraryEntry> entries, {
  required DateTime now,
  Duration window = const Duration(days: 30),
  bool offline = false,
}) {
  final since = now.subtract(window);
  final recent = [
    for (final entry in entries)
      if (entry.local?.addedAt case final at? when at.isAfter(since))
        (at, entry.trackForDisplay(offline: offline)),
  ];
  recent.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final (_, track) in recent) track];
}

bool _sameFile(Track cloud, Track device) {
  final cloudName = cloud.fileName;
  final deviceName = device.fileName;
  if (cloudName != null &&
      deviceName != null &&
      (_displayName(deviceName) == _displayName(cloudName) ||
          safeFileName(deviceName) == cloudName)) {
    return true;
  }
  return _comparable(cloud.title) == _comparable(device.title);
}

// The API preserves Unicode and spaces in display filenames. Only the
// storage key uses safeFileName; comparing just that loses uploaded files
// when their embedded title differs from their filename.
String _displayName(String name) {
  final base = name.replaceAll('\\', '/').split('/').last;
  final dot = base.lastIndexOf('.');
  if (dot < 0) return base;
  return '${base.substring(0, dot)}${base.substring(dot).toLowerCase()}';
}

String _comparable(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// The server's object name for an uploaded filename (`audio.SafeFileName`):
/// ASCII letters, digits, `-` and `_` with the lowercase extension, for
/// example "آهنگ من.MP3" becomes "track.mp3".
String safeFileName(String name) {
  var base = name.replaceAll('\\', '/').split('/').last;
  if (base == '.' || base == '..') base = '';
  final dot = base.lastIndexOf('.');
  final ext = dot < 0 ? '' : base.substring(dot).toLowerCase();
  final stemSource = dot < 0 ? base : base.substring(0, dot);
  var stem = stemSource.runes.map((rune) {
    final ok = (rune >= 0x30 && rune <= 0x39) ||
        (rune >= 0x41 && rune <= 0x5a) ||
        (rune >= 0x61 && rune <= 0x7a) ||
        rune == 0x2d ||
        rune == 0x5f;
    return ok ? String.fromCharCode(rune) : '_';
  }).join();
  stem = stem.replaceAll(RegExp(r'^_+|_+$'), '');
  if (stem.length > 80) stem = stem.substring(0, 80);
  if (stem.isEmpty) stem = 'track';
  return '$stem$ext';
}

/// Where [track], as the unified library lists it, is kept: device tracks
/// have `device:` IDs, and a cloud track with a device file is synced.
TrackLocation locationOf(Track track) => switch (track) {
      Track(isLocal: false) => TrackLocation.server,
      Track(id: final id) when id.startsWith('device:') => TrackLocation.device,
      _ => TrackLocation.synced,
    };
