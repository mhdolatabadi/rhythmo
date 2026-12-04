import 'package:rhythmo/features/bale_archive/bale_archive.dart';
import 'package:rhythmo/features/for_you/data/for_you.dart';
import 'package:rhythmo/features/feedback/feedback_api.dart';
import 'package:rhythmo/features/settings/data/storage_request.dart';
import 'package:rhythmo/features/admin/data/admin_account.dart';
import 'package:rhythmo/features/admin/data/admin_song_reports.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:rhythmo/features/social/data/social.dart';
import 'package:rhythmo/features/admin/data/admin_profile_reports.dart';
import 'package:rhythmo/core/network/network_status.dart';
import 'package:rhythmo/core/offline/response_cache.dart';
import 'package:rhythmo/features/auth/data/auth_models.dart';
import 'package:rhythmo/features/bots/data/messenger_bot.dart';
import 'package:rhythmo/features/library/data/track.dart';
import 'package:rhythmo/features/link_import/data/link_import.dart';
import 'package:rhythmo/features/lyrics/data/lyrics.dart';
import 'package:rhythmo/features/playlists/data/playlist.dart';
import 'package:rhythmo/features/upload/data/upload_models.dart';
import 'package:rhythmo/features/store/data/store_catalog.dart';
import 'package:rhythmo/features/likes/data/likes.dart';
import 'package:rhythmo/features/notifications/data/notifications.dart';

class ApiException implements Exception {
  const ApiException(this.message,
      {this.statusCode, this.code, this.details = const {}});

  final String message;
  final int? statusCode;

  /// Machine-readable error from the API body, for example `email_taken`.
  final String? code;

  /// The rest of the error body, for example the invalid `field`, or the
  /// latest `track` on a version conflict.
  final Map<String, dynamic> details;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

abstract interface class AuthApi {
  /// Signs up. Returns the session, or null when the server mailed a code
  /// to finish with [confirmRegistration] instead; it answers that way
  /// whether or not the address already has an account.
  Future<AuthSession?> register(String email, String password);

  /// Creates the account waiting for [email] with the mailed [code].
  Future<AuthSession> confirmRegistration(String email, String code);

  /// Mails a password reset code if [email] has an account. It succeeds the
  /// same way when it has none.
  Future<void> forgotPassword(String email);

  /// Sets a new password with a mailed reset code, ending every other
  /// session.
  Future<AuthSession> resetPassword(String email, String code, String password);
  Future<AuthSession> login(String email, String password);
  Future<AuthUser> me(String token);

  /// Sets the public name shown on the account's public playlists; an
  /// empty name clears it.
  Future<AuthUser> setDisplayName(String token, String name);

  /// Deletes the signed-in account and everything in it for good. The
  /// password is checked again; a wrong one fails with `invalid_password`.
  Future<void> deleteAccount(String token, String password);

  /// Ends every session of the account, on every device, and returns a new
  /// session so this device stays signed in.
  Future<AuthSession> revokeSessions(String token);

  /// Mails a new email verification code, replacing the last one, and
  /// returns when it expires.
  Future<DateTime> sendEmailCode(String token);

  /// Confirms the account's address with the emailed [code].
  Future<AuthUser> verifyEmail(String token, String code);

  /// Corrects the address of an account that hasn't verified it yet; a new
  /// code goes to the new address unless [codeSent] is false.
  Future<({AuthUser user, bool codeSent})> changeEmail(
      String token, String email);
}

/// A short-lived URL that saves one cloud track as a file under its edited
/// name; the server sends `Content-Disposition` with [fileName].
class DownloadLink {
  const DownloadLink({
    required this.url,
    required this.expiresAt,
    required this.fileName,
    required this.version,
    required this.tagsUpToDate,
  });

  factory DownloadLink.fromJson(Map<String, dynamic> json) => DownloadLink(
        url: Uri.parse(json['url'] as String),
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        fileName: json['fileName'] as String,
        version: (json['version'] as num).toInt(),
        tagsUpToDate: json['tagsUpToDate'] == true,
      );

  final Uri url;
  final DateTime expiresAt;
  final String fileName;

  /// The track's metadata version the file is for; a saved copy for another
  /// version is out of date.
  final int version;

  /// False when the file's embedded tags cannot match the saved metadata
  /// (its format has no tag writer, or rewriting failed).
  final bool tagsUpToDate;
}

/// A short-lived URL for playing one track.
class StreamLink {
  const StreamLink(this.url, this.expiresAt);

  final Uri url;
  final DateTime expiresAt;
}

class TrackLibrary {
  const TrackLibrary({
    required this.tracks,
    required this.usedBytes,
    required this.limitBytes,
    this.importsInProgress = 0,
  });

  final List<Track> tracks;
  final int usedBytes;
  final int limitBytes;

  /// Bot imports not in [tracks] yet.
  final int importsInProgress;
}

/// Covers owners choose for their cloud tracks (#225).
abstract interface class TrackCoversApi {
  /// Sets or replaces the cover of [trackId] from a JPEG, PNG or GIF. Like a
  /// metadata edit it is based on [version] and returns the updated track.
  Future<Track> setTrackCover(
      String token, String trackId, int version, Uint8List image);
}

abstract interface class TracksApi {
  Future<TrackLibrary> listTracks(String token);
  Future<StreamLink> streamLink(String token, String trackId);

  /// One of the user's own cloud tracks, as the server has it now.
  Future<Track> getTrack(String token, String trackId);

  /// A link to save a cloud track. While an edit's embedded tags are still
  /// being written this fails with HTTP 409 `tags_pending`; try again a few
  /// seconds later rather than saving the file with old tags.
  Future<DownloadLink> downloadLink(String token, String trackId);
  Future<UploadTicket> createUpload(
      String token, String fileName, int sizeBytes);
  Future<Track> completeUpload(String token, String trackId);
  Future<Track> updateTrackMetadata(
    String token,
    String trackId, {
    required int version,
    String? fileName,
    required String title,
    String? artist,
    String? album,
    String? albumArtist,
    String? composer,
    String? genre,
    int? year,
    int? trackNumber,
    int? discNumber,
    String? comment,
  });
  Future<void> deleteTrack(String token, String trackId);

  /// A playback link for a track in a playlist shared with [shareToken].
  Future<StreamLink> sharedStreamLink(
      String? token, String shareToken, String trackId);

  /// A playback link for a track another member added to a collaborative
  /// playlist the user belongs to.
  Future<StreamLink> playlistStreamLink(
      String token, String playlistId, String trackId);

  /// A playback link for a public store song; no account is needed.
  Future<StreamLink> storeStreamLink(String? token, String id);
}

/// Shared goals and occasion collections for playlists (#276).
abstract interface class PlaylistGoalsApi {
  /// Sets the playlist's shared goal, or with null clears it; owner and
  /// admins only.
  Future<void> setPlaylistGoal(String token, String playlistId, int? goal);

  /// Files the playlist under the listener's own [occasion]; "" takes it
  /// out.
  Future<void> setPlaylistOccasion(
      String token, String playlistId, String occasion);
}

abstract interface class PlaylistsApi {
  Future<List<Playlist>> listPlaylists(String token);
  Future<Playlist> getPlaylist(String token, String playlistId);
  Future<Playlist> createPlaylist(String token, String name);

  /// Renames the playlist, and sets its channel description unless
  /// [description] is null. Its owner and admins may.
  Future<Playlist> renamePlaylist(String token, String playlistId, String name,
      {String? description});
  Future<Playlist> replacePlaylistTracks(
      String token, String playlistId, List<String> trackIds);
  Future<void> deletePlaylist(String token, String playlistId);

  /// Shares the playlist by link and returns its share token; sharing again
  /// returns the same one. [public] lists it among the popular playlists
  /// (true) or keeps it to people with the link (false); null keeps what
  /// it was.
  Future<PlaylistShare> sharePlaylist(String token, String playlistId,
      {bool? public});

  /// Stops sharing; the old link stops working.
  Future<void> unsharePlaylist(String token, String playlistId);
  Future<SharedPlaylist> getSharedPlaylist(String? token, String shareToken);

  /// Copies a shared playlist and its tracks into the caller's account.
  Future<Playlist> saveSharedPlaylist(String token, String shareToken);

  /// Likes or unlikes a shared playlist; doing it twice is the same as once.
  Future<PlaylistLikes> setPlaylistLike(
      String token, String shareToken, bool liked);

  /// Public playlists, most liked first.
  Future<List<PublicPlaylist>> listPublicPlaylists(String? token);

  /// An admin takes a public playlist out of the popular list, or puts it
  /// back. The playlist and its link stay as they are.
  Future<void> setPopularPlaylistHidden(
      String token, String shareToken, bool hidden);

  /// An admin deletes a shared playlist, whoever owns it. Its tracks stay
  /// in their owners' libraries.
  Future<void> deletePublicPlaylist(String token, String shareToken);

  /// Makes a new collaboration link and returns its token; the old link
  /// stops working.
  Future<String> createCollabLink(String token, String playlistId);

  /// Turns the collaboration link off; members stay.
  Future<void> revokeCollabLink(String token, String playlistId);

  /// Joins the playlist with this collaboration link.
  Future<Playlist> joinPlaylist(String token, String collabToken);

  /// The owner takes a member out, with the tracks they added.
  Future<void> removePlaylistMember(
      String token, String playlistId, String memberId);

  /// Leaves a collaborative playlist, taking one's tracks out of it.
  Future<void> leavePlaylist(String token, String playlistId);

  /// The owner makes a member an admin, or a plain member again.
  Future<void> setPlaylistMemberAdmin(
      String token, String playlistId, String memberId, bool admin);
}

/// A playlist's share link as its owner set it. [pending] is true while a
/// request to list it publicly waits for an admin (#322).
typedef PlaylistShare = ({String shareToken, bool isPublic, bool pending});

/// Public playlists as channels: subscribing, and the notices of audio
/// added to them.
abstract interface class NotificationsApi {
  /// Subscribes to a public playlist or unsubscribes; doing it twice is the
  /// same as once.
  Future<PlaylistSubscription> setPlaylistSubscription(
      String token, String shareToken, bool subscribed);

  /// Mutes or unmutes a channel this account subscribed to.
  Future<PlaylistSubscription> setPlaylistMuted(
      String token, String shareToken, bool muted);

  /// The public playlists this account subscribed to, unread ones first.
  Future<List<SubscribedPlaylist>> listSubscriptions(String token);

  /// The newest notices and how many are unread.
  Future<({List<PlaylistNotification> notifications, int unread})>
      listNotifications(String token);

  Future<int> unreadNotificationCount(String token);

  /// Marks the notices with [ids] read, or all of them when it is empty.
  Future<void> markNotificationsRead(String token,
      {List<String> ids = const []});
}

abstract interface class BotsApi {
  Future<List<MessengerBot>> listBots(String token);
  Future<BotLinkCode> createBotLinkCode(String token);

  /// Has the bot post a track into the account's linked chats.
  Future<void> sendTrackToBot(String token, String provider, String trackId);
}

/// Syncing a Telegram or Bale channel into a playlist (#430): its owner or an
/// admin gets a code, makes the bot an admin of the channel and posts the
/// code there.
abstract interface class BotChannelsApi {
  Future<BotLinkCode> createChannelCode(String token, String playlistId);
  Future<List<SyncedChannel>> listSyncedChannels(
      String token, String playlistId);
  Future<void> removeSyncedChannel(
      String token, String playlistId, SyncedChannel channel);
}

/// Song lyrics, which the server looks up on LRCLIB; the app never calls
/// LRCLIB itself.
abstract interface class TranscriptionApi {
  Future<Map<String, dynamic>> transcription(String token, String trackId,
      {bool start = false, String? language, bool regenerate = false});
}

abstract interface class LyricsApi {
  /// The lyrics of [track], asked for the way it is played: the user's own
  /// track, someone else's through its collaborative playlist, or through
  /// a shared link (where [token] may be null on a public playlist).
  /// [duration] is how long the track plays, which helps matching.
  Future<TrackLyrics> trackLyrics(String? token, Track track,
      {Duration? duration});

  /// Other LRCLIB entries the track's owner may pick: for the track itself,
  /// or for the free text in [query].
  Future<List<LyricsMatch>> lyricsCandidates(String token, String trackId,
      {String query = ''});

  /// Makes LRCLIB entry [lrclibId] the lyrics of the owner's track.
  Future<TrackLyrics> chooseLyrics(String token, String trackId, int lrclibId);
}

/// A song «این آهنگ چیه؟» recognised, among the tracks the listener may
/// play.
class SongMatch {
  const SongMatch({
    required this.track,
    required this.confidence,
    required this.source,
  });

  factory SongMatch.fromJson(Map<String, dynamic> json) {
    final storeTrack = json['storeTrack'];
    if (json['source'] == 'store' && storeTrack is Map<String, dynamic>) {
      return SongMatch(
        track: Track.fromStoreJson(storeTrack),
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
        source: SongMatchSource.store,
      );
    }
    final shareToken = json['shareToken'] as String?;
    return SongMatch(
      track: Track.fromJson(json['track'] as Map<String, dynamic>,
          sharedVia: shareToken, viaPlaylist: json['playlistId'] as String?),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      source: switch (json['source']) {
        'playlist' => SongMatchSource.playlist,
        'public' => SongMatchSource.public,
        _ => SongMatchSource.library,
      },
    );
  }

  /// The track, ready to play through the way it was found.
  final Track track;

  /// How sure the match is, from 0 to 1.
  final double confidence;
  final SongMatchSource source;

  /// Whether the song is someone else's and can be added to the library.
  bool get canSave => source != SongMatchSource.library;
}

/// Where a recognised song was found: the listener's own library, a
/// collaborative playlist they belong to, a public playlist, or (for a
/// listener without an account) the public store.
enum SongMatchSource { library, playlist, public, store }

/// «این آهنگ چیه؟»: recognises a recorded snippet among the songs in
/// rhythmo the listener may play.
abstract interface class IdentifyApi {
  /// The best match for [wav], or null when nothing matched. Without a
  /// [token] only the public store is searched.
  Future<SongMatch?> identifySong(String? token, Uint8List wav);

  /// Copies a song found in someone else's playlist into the library.
  Future<Track> saveIdentifiedSong(String token, SongMatch match);
}

/// The account's recently played tracks, the same on every device.
abstract interface class HistoryApi {
  /// Tracks the user played, most recent first, each once. Someone else's
  /// track in a collaborative playlist comes with that playlist, to be
  /// played through it.
  Future<List<Track>> listHistory(String token, {int? limit});

  /// Adds a play the app counted as a real listen.
  Future<void> recordPlay(String token, String trackId, {String? playlistId});

  /// Forgets everything the user played.
  Future<void> clearHistory(String token);
}

class ApiClient
    implements
        AuthApi,
        TracksApi,
        TrackCoversApi,
        HistoryApi,
        PlaylistsApi,
        BotsApi,
        BotChannelsApi,
        LinkImportsApi,
        LyricsApi,
        TranscriptionApi,
        IdentifyApi,
        StoreApi,
        LikesApi,
        NotificationsApi,
        AdminApi,
        AdminSongReportsApi,
        FeedbackApi,
        AdminQuotaApi,
        StorageRequestApi,
        BaleArchiveApi,
        BaleTopicCatalogApi,
        ForYouApi,
        SocialApi,
        AdminProfileReportsApi {
  ApiClient(this.baseUri,
      {http.Client? httpClient, this.offlineCache, this.network})
      : _httpClient = httpClient ?? http.Client();

  /// Where the answers the app needs offline are kept; null keeps none.
  final ResponseCache? offlineCache;

  /// Told whether each request reached the server.
  final NetworkStatus? network;

  /// The reads worth keeping for offline use: the account, its music,
  /// playlists, likes, history, notifications and lyrics, and the public
  /// playlists a guest browses. Never links, which expire, nor admin pages.
  static final _offlinePaths = RegExp(r'^/api/v1/('
      r'me|tracks|playlists(/[^/?]+)?|subscriptions|'
      r'notifications(/unread-count)?|public-playlists|'
      r'shared-playlists/[^/?]+|likes\?.*|history(\?.*)?|'
      r'(tracks|playlists/[^/?]+/tracks)/[^/?]+/lyrics(\?.*)?'
      r')$');

  /// The account a request is for, without the token itself.
  static String _scope(String? token) => token == null
      ? 'guest'
      : sha256.convert(utf8.encode(token)).toString().substring(0, 24);

  String? _offlineKey(String method, String path, String? token) =>
      offlineCache != null && method == 'GET' && _offlinePaths.hasMatch(path)
          ? '${_scope(token)}|$path'
          : null;

  Future<Map<String, dynamic>?> _offlineAnswer(String? key) async {
    if (key == null) return null;
    final raw = await offlineCache!.read(key);
    return raw == null ? null : _decode(raw);
  }

  /// Forgets every answer kept for offline use, for example on sign-out.
  Future<void> forgetOffline() async => offlineCache?.clear();

  @override
  Future<BaleTopicCatalog> baleTopics(String token) async {
    final body =
        await _send('GET', '/api/v1/admin/bale-archive/topics', token: token);
    return BaleTopicCatalog.fromJson(body);
  }

  @override
  Future<void> refreshBaleTopics(String token) async {
    await _send('POST', '/api/v1/admin/bale-archive/scan', token: token);
  }

  @override
  Future<void> importBaleTopic(String token, String key) async {
    await _send('POST', '/api/v1/admin/bale-archive/topics/import',
        token: token, body: {'key': key});
  }

  @override
  Future<BaleArchivePage> previewBaleArchive(
    String token, {
    int? before,
  }) async {
    final body = await _send(
      'GET',
      '/api/v1/admin/bale-archive/preview${before == null ? '' : '?before=$before'}',
      token: token,
      requestTimeout: const Duration(seconds: 80),
    );
    return BaleArchivePage.fromJson(body);
  }

  @override
  Future<BaleArchiveJob> importBaleLecture(
    String token,
    BaleLecture lecture,
  ) async {
    final body = await _send(
      'POST',
      '/api/v1/admin/bale-archive/import',
      token: token,
      body: {
        'id': lecture.id,
        'date': lecture.date,
        'topic': lecture.topic,
        'session': lecture.session,
      },
      requestTimeout: const Duration(seconds: 80),
    );
    return BaleArchiveJob.fromJson(body);
  }

  @override
  Future<List<BaleArchiveJob>> baleArchiveJobs(String token) async {
    final body = await _send(
      'GET',
      '/api/v1/admin/bale-archive/imports',
      token: token,
    );
    return [
      for (final job in body['imports'] as List<dynamic>)
        BaleArchiveJob.fromJson(job as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> submitFeedback(
          String token, String kind, String subject, String body) =>
      _send('POST', '/api/v1/feedback',
          token: token,
          body: {'kind': kind, 'subject': subject, 'body': body},
          expectBody: false);
  @override
  Future<List<Map<String, dynamic>>> feedbackInbox(String token) async {
    final body = await _send('GET', '/api/v1/admin/feedback', token: token);
    return (body['feedback'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<void> resolveFeedback(String token, String id) =>
      _send('POST', '/api/v1/admin/feedback/${Uri.encodeComponent(id)}/resolve',
          token: token, expectBody: false);
  @override
  Future<List<AdminSongReport>> songReports(String token) async {
    final body = await _send('GET', '/api/v1/admin/store/reports?limit=100',
        token: token);
    return [
      for (final item in body['reports'] as List<dynamic>)
        AdminSongReport.fromJson(item as Map<String, dynamic>)
    ];
  }

  @override
  Future<void> moderateSong(String token, String entryId,
          {required bool remove}) =>
      _send(remove ? 'DELETE' : 'POST',
          '/api/v1/admin/store/tracks/${Uri.encodeComponent(entryId)}${remove ? '' : '/dismiss-reports'}',
          token: token, expectBody: false);

  @override
  Future<AdminAccount> increaseStorageQuota(
      String token, String accountId, int bytes) async {
    final body = await _send('PATCH',
        '/api/v1/admin/accounts/${Uri.encodeComponent(accountId)}/storage-quota',
        token: token, body: {'bytes': bytes});
    return AdminAccount.fromJson(body);
  }

  @override
  Future<StorageRequest?> myStorageRequest(String token) async {
    final body = await _send('GET', '/api/v1/me/storage-request', token: token);
    return body.isEmpty ? null : StorageRequest.fromJson(body);
  }

  @override
  Future<StorageRequest> requestStorage(String token, int bytes,
      {String reason = ''}) async {
    final body = await _send('POST', '/api/v1/me/storage-request',
        token: token, body: {'bytes': bytes, 'reason': reason});
    return StorageRequest.fromJson(body);
  }

  @override
  Future<List<PendingStorageRequest>> pendingStorageRequests(
      String token) async {
    final body =
        await _send('GET', '/api/v1/admin/storage-requests', token: token);
    return [
      for (final item in body['requests'] as List<dynamic>)
        PendingStorageRequest.fromJson(item as Map<String, dynamic>)
    ];
  }

  @override
  Future<void> decideStorageRequest(String token, String id,
          {required bool approved, int bytes = 0, String reason = ''}) =>
      _send(
          'PATCH', '/api/v1/admin/storage-requests/${Uri.encodeComponent(id)}',
          token: token,
          body: {
            'approved': approved,
            if (approved) 'bytes': bytes,
            'reason': reason
          });

  static const _timeout = Duration(seconds: 15);

  /// How long the app waits for lyrics; see [trackLyrics].
  static const lyricsTimeout = Duration(seconds: 30);

  final Uri baseUri;
  final http.Client _httpClient;

  @override
  Future<List<PendingPublication>> listPendingPublications(String token) async {
    final body = await _send('GET', '/api/v1/admin/publications', token: token);
    return [
      for (final json in body['publications'] as List<dynamic>)
        PendingPublication.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> reviewPublication(
      String token, PendingPublication publication, bool approved,
      {String reason = ''}) async {
    final kind = switch (publication.kind) {
      PublicationKind.playlist => 'playlists',
      PublicationKind.track => 'tracks',
      PublicationKind.profile => 'profiles',
    };
    await _send('PATCH',
        '/api/v1/admin/publications/$kind/${Uri.encodeComponent(publication.id)}',
        token: token,
        body: {
          'approved': approved,
          if (reason.isNotEmpty) 'reason': reason,
        });
  }

  @override
  Future<AdminAccountPage> listAccounts(String token,
      {String query = '', int offset = 0}) async {
    final body = await _send('GET',
        '/api/v1/admin/accounts?q=${Uri.encodeQueryComponent(query)}&offset=$offset',
        token: token);
    return (
      accounts: [
        for (final json in body['accounts'] as List<dynamic>)
          AdminAccount.fromJson(json as Map<String, dynamic>),
      ],
      hasMore: body['hasMore'] == true,
    );
  }

  @override
  Future<AdminAccount> setAccountVerification(
      String token, String accountId, bool verified) async {
    final body = await _send('PATCH',
        '/api/v1/admin/accounts/${Uri.encodeComponent(accountId)}/verification',
        token: token, body: {'verified': verified});
    return AdminAccount.fromJson(body);
  }

  /// Uses the same authorization context as playback, never a public
  /// object URL. A 404 means the file has no usable embedded picture.
  Future<Uint8List?> trackArtwork(String? token, Track track) async {
    final id = Uri.encodeComponent(track.id);
    final path = track.fromStore
        ? '/api/v1/store/tracks/$id/artwork'
        : track.sharedVia != null
            ? '/api/v1/shared-playlists/${Uri.encodeComponent(track.sharedVia!)}/tracks/$id/artwork'
            : track.viaPlaylist != null
                ? '/api/v1/playlists/${Uri.encodeComponent(track.viaPlaylist!)}/tracks/$id/artwork'
                : '/api/v1/tracks/$id/artwork';
    if (!track.playsWithoutAccount && token == null) return null;
    final key = offlineCache == null
        ? null
        : '${_scope(token)}|$path|${track.embeddedTags.version ?? 0}';
    final http.Response response;
    try {
      response = await _httpClient.get(
        // The version keeps a browser from showing a replaced cover.
        baseUri
            .resolve(path)
            .replace(queryParameters: {'v': '${track.version}'}),
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      ).timeout(_timeout);
    } catch (_) {
      network?.reportFailure();
      // Offline, the cover seen last time.
      if (key != null) return offlineCache!.readBytes(key);
      rethrow;
    }
    if (response.statusCode != 200 ||
        response.bodyBytes.length > 512 * 1024 ||
        response.headers['content-type'] != 'image/jpeg') {
      return null;
    }
    if (key != null) {
      unawaited(offlineCache!.writeBytes(key, response.bodyBytes));
    }
    return response.bodyBytes;
  }

  Future<void> checkHealth() async {
    final body = await _send('GET', '/api/v1/health');
    if (body['status'] != 'ok') {
      throw const ApiException('Server returned an invalid health response.');
    }
  }

  @override
  Future<AuthSession?> register(String email, String password) async {
    final body = await _send('POST', '/api/v1/auth/register',
        body: {'email': email, 'password': password});
    if (body['token'] == null) return null;
    return AuthSession.fromJson(body);
  }

  @override
  Future<AuthSession> confirmRegistration(String email, String code) async {
    final body = await _send('POST', '/api/v1/auth/register/confirm',
        body: {'email': email, 'code': code});
    return AuthSession.fromJson(body);
  }

  @override
  Future<void> forgotPassword(String email) async {
    await _send('POST', '/api/v1/auth/password/forgot', body: {'email': email});
  }

  @override
  Future<AuthSession> resetPassword(
      String email, String code, String password) async {
    final body = await _send('POST', '/api/v1/auth/password/reset',
        body: {'email': email, 'code': code, 'password': password});
    return AuthSession.fromJson(body);
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    final body = await _send('POST', '/api/v1/auth/login',
        body: {'email': email, 'password': password});
    return AuthSession.fromJson(body);
  }

  @override
  Future<AuthUser> me(String token) async {
    final body = await _send('GET', '/api/v1/me', token: token);
    return AuthUser.fromJson(body);
  }

  @override
  Future<AuthUser> setDisplayName(String token, String name) async {
    final body = await _send('PATCH', '/api/v1/me',
        token: token, body: {'displayName': name});
    return AuthUser.fromJson(body);
  }

  @override
  Future<void> deleteAccount(String token, String password) async {
    await _send('DELETE', '/api/v1/me',
        token: token, body: {'password': password}, expectBody: false);
  }

  @override
  Future<AuthSession> revokeSessions(String token) async {
    final body =
        await _send('POST', '/api/v1/auth/sessions/revoke', token: token);
    return AuthSession.fromJson(body);
  }

  @override
  Future<DateTime> sendEmailCode(String token) async {
    final body = await _send('POST', '/api/v1/me/email/code', token: token);
    return DateTime.parse(body['expiresAt'] as String);
  }

  @override
  Future<AuthUser> verifyEmail(String token, String code) async {
    final body = await _send('POST', '/api/v1/me/email/verify',
        token: token, body: {'code': code});
    return AuthUser.fromJson(body);
  }

  @override
  Future<({AuthUser user, bool codeSent})> changeEmail(
      String token, String email) async {
    final body = await _send('PUT', '/api/v1/me/email',
        token: token, body: {'email': email});
    return (
      user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
      codeSent: body['codeSent'] == true,
    );
  }

  @override
  Future<TrackLibrary> listTracks(String token) async {
    final body = await _send('GET', '/api/v1/tracks', token: token);
    final storage = body['storage'] as Map<String, dynamic>;
    return TrackLibrary(
      tracks: (body['tracks'] as List<dynamic>)
          .map((json) => Track.fromJson(json as Map<String, dynamic>))
          .toList(),
      usedBytes: (storage['usedBytes'] as num).toInt(),
      limitBytes: (storage['limitBytes'] as num).toInt(),
      importsInProgress: (body['importsInProgress'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<Track> getTrack(String token, String trackId) async {
    final body = await _send(
        'GET', '/api/v1/tracks/${Uri.encodeComponent(trackId)}',
        token: token);
    return Track.fromJson(body);
  }

  @override
  Future<DownloadLink> downloadLink(String token, String trackId) async {
    final body = await _send(
        'GET', '/api/v1/tracks/${Uri.encodeComponent(trackId)}/download',
        token: token);
    return DownloadLink.fromJson(body);
  }

  @override
  Future<StreamLink> streamLink(String token, String trackId) async {
    return _streamLink('/api/v1/tracks/$trackId/stream', token);
  }

  /// Asks [path] for a play link. In a browser the server may answer with
  /// its own link, relative to the API, that skips a large cover tag at the
  /// start of an MP3 so playback starts at once (#375).
  Future<StreamLink> _streamLink(String path, String? token) async {
    final body =
        await _send('GET', kIsWeb ? '$path?client=web' : path, token: token);
    return StreamLink(
      baseUri.resolve(body['url'] as String),
      DateTime.parse(body['expiresAt'] as String),
    );
  }

  @override
  Future<UploadTicket> createUpload(
      String token, String fileName, int sizeBytes) async {
    final body = await _send('POST', '/api/v1/tracks/uploads',
        token: token, body: {'fileName': fileName, 'sizeBytes': sizeBytes});
    return UploadTicket.fromJson(body);
  }

  @override
  Future<Track> completeUpload(String token, String trackId) async {
    final body =
        await _send('POST', '/api/v1/tracks/$trackId/complete', token: token);
    return Track.fromJson(body);
  }

  @override
  Future<Track> updateTrackMetadata(
    String token,
    String trackId, {
    required int version,
    String? fileName,
    required String title,
    String? artist,
    String? album,
    String? albumArtist,
    String? composer,
    String? genre,
    int? year,
    int? trackNumber,
    int? discNumber,
    String? comment,
  }) async {
    final body =
        await _send('PATCH', '/api/v1/tracks/$trackId', token: token, body: {
      'version': version,
      if (fileName != null) 'fileName': fileName,
      'title': title,
      'artist': artist,
      'album': album,
      'albumArtist': albumArtist,
      'composer': composer,
      'genre': genre,
      'year': year,
      'trackNumber': trackNumber,
      'discNumber': discNumber,
      'comment': comment,
    });
    return Track.fromJson(body);
  }

  @override
  Future<Track> setTrackCover(
      String token, String trackId, int version, Uint8List image) async {
    final request = http.Request('PUT',
        baseUri.resolve('/api/v1/tracks/${Uri.encodeComponent(trackId)}/cover'))
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['If-Match'] = '"$version"'
      ..headers['Content-Type'] = 'application/octet-stream'
      ..bodyBytes = image;
    final response = await _httpClient
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 60));
    final decoded = _decode(response.body);
    if (response.statusCode != 200 || decoded == null) {
      final code = decoded?['error'];
      throw ApiException(
        'Server returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
        code: code is String ? code : null,
        details: decoded ?? const {},
      );
    }
    return Track.fromJson(decoded);
  }

  @override
  Future<void> deleteTrack(String token, String trackId) async {
    await _send('DELETE', '/api/v1/tracks/$trackId',
        token: token, expectBody: false);
  }

  @override
  Future<List<Playlist>> listPlaylists(String token) async {
    final body = await _send('GET', '/api/v1/playlists', token: token);
    return (body['playlists'] as List<dynamic>)
        .map((json) => Playlist.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PlaylistShare> sharePlaylist(String token, String playlistId,
      {bool? public}) async {
    final body = await _send(
        'POST', '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/share',
        token: token, body: public == null ? null : {'public': public});
    return (
      shareToken: body['shareToken'] as String,
      isPublic: body['public'] == true,
      pending: body['publicReview'] == 'pending',
    );
  }

  @override
  Future<PlaylistLikes> setPlaylistLike(
      String token, String shareToken, bool liked) async {
    final body = await _send(liked ? 'PUT' : 'DELETE',
        '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}/like',
        token: token);
    return PlaylistLikes.fromJson(body);
  }

  @override
  Future<PlaylistSubscription> setPlaylistSubscription(
      String token, String shareToken, bool subscribed) async {
    final body = await _send(
        subscribed ? 'PUT' : 'DELETE',
        '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}'
        '/subscription',
        token: token);
    return PlaylistSubscription.fromJson(body);
  }

  @override
  Future<PlaylistSubscription> setPlaylistMuted(
      String token, String shareToken, bool muted) async {
    final body = await _send(
        muted ? 'PUT' : 'DELETE',
        '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}'
        '/subscription/mute',
        token: token);
    return PlaylistSubscription.fromJson(body);
  }

  @override
  Future<List<SubscribedPlaylist>> listSubscriptions(String token) async {
    final body = await _send('GET', '/api/v1/subscriptions', token: token);
    return [
      for (final json in body['playlists'] as List<dynamic>)
        SubscribedPlaylist.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<({List<PlaylistNotification> notifications, int unread})>
      listNotifications(String token) async {
    final body = await _send('GET', '/api/v1/notifications', token: token);
    return (
      notifications: [
        for (final json in body['notifications'] as List<dynamic>)
          PlaylistNotification.fromJson(json as Map<String, dynamic>),
      ],
      unread: body['unreadCount'] as int? ?? 0,
    );
  }

  @override
  Future<int> unreadNotificationCount(String token) async {
    final body =
        await _send('GET', '/api/v1/notifications/unread-count', token: token);
    return body['unreadCount'] as int? ?? 0;
  }

  @override
  Future<void> markNotificationsRead(String token,
      {List<String> ids = const []}) async {
    await _send('POST', '/api/v1/notifications/read',
        token: token, body: {'ids': ids}, expectBody: false);
  }

  @override
  Future<List<PublicPlaylist>> listPublicPlaylists(String? token) async {
    final body = await _send('GET', '/api/v1/public-playlists', token: token);
    return [
      for (final json in body['playlists'] as List<dynamic>)
        PublicPlaylist.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> setPopularPlaylistHidden(
      String token, String shareToken, bool hidden) async {
    await _send('PATCH',
        '/api/v1/admin/public-playlists/${Uri.encodeComponent(shareToken)}',
        token: token, body: {'hidden': hidden});
  }

  @override
  Future<void> deletePublicPlaylist(String token, String shareToken) async {
    await _send('DELETE',
        '/api/v1/admin/public-playlists/${Uri.encodeComponent(shareToken)}',
        token: token, expectBody: false);
  }

  @override
  Future<void> unsharePlaylist(String token, String playlistId) async {
    await _send(
        'DELETE', '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/share',
        token: token, expectBody: false);
  }

  @override
  Future<SharedPlaylist> getSharedPlaylist(
      String? token, String shareToken) async {
    final body = await _send(
        'GET', '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}',
        token: token);
    return SharedPlaylist.fromJson(shareToken, body);
  }

  @override
  Future<Playlist> saveSharedPlaylist(String token, String shareToken) async {
    final body = await _send('POST',
        '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}/save',
        token: token);
    return Playlist.fromJson(body);
  }

  @override
  Future<StreamLink> sharedStreamLink(
      String? token, String shareToken, String trackId) async {
    return _streamLink(
        '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}'
        '/tracks/${Uri.encodeComponent(trackId)}/stream',
        token);
  }

  @override
  Future<StreamLink> playlistStreamLink(
      String token, String playlistId, String trackId) async {
    return _streamLink(
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}'
        '/tracks/${Uri.encodeComponent(trackId)}/stream',
        token);
  }

  @override
  Future<StreamLink> storeStreamLink(String? token, String id) async {
    return _streamLink(
        '/api/v1/store/tracks/${Uri.encodeComponent(id)}/stream', token);
  }

  /// [path] with the non-empty [query] parameters.
  static String _withQuery(String path, Map<String, String?> query) {
    final kept = {
      for (final entry in query.entries)
        if (entry.value != null && entry.value!.isNotEmpty)
          entry.key: entry.value!,
    };
    return kept.isEmpty ? path : '$path?${Uri(queryParameters: kept).query}';
  }

  @override
  Future<StorePage<Track>> storeTracks(
    String? token, {
    String query = '',
    String? artist,
    String? album,
    int offset = 0,
  }) async {
    final body = await _send(
        'GET',
        _withQuery('/api/v1/store/tracks', {
          'q': query.trim(),
          'artist': artist,
          'album': album,
          if (offset > 0) 'offset': '$offset',
        }),
        token: token);
    return StorePage(
      [
        for (final json in body['tracks'] as List<dynamic>)
          Track.fromStoreJson(json as Map<String, dynamic>),
      ],
      hasMore: body['hasMore'] == true,
    );
  }

  @override
  Future<StorePage<Track>> storeRanked(String? token, StoreRanking ranking,
      {int offset = 0}) async {
    final body = await _send(
        'GET',
        _withQuery('/api/v1/store/${ranking.wire}',
            {'limit': '20', if (offset > 0) 'offset': '$offset'}),
        token: token);
    return StorePage(
      [
        for (final json in body['tracks'] as List<dynamic>)
          Track.fromStoreJson(json as Map<String, dynamic>),
      ],
      hasMore: body['hasMore'] == true,
    );
  }

  @override
  Future<Track> storeTrack(String? token, String id) async {
    final body = await _send(
        'GET', '/api/v1/store/tracks/${Uri.encodeComponent(id)}',
        token: token);
    return Track.fromStoreJson(body);
  }

  @override
  Future<StorePage<StoreArtist>> storeArtists(String? token,
      {String query = '', int offset = 0}) async {
    final body = await _send(
        'GET',
        _withQuery('/api/v1/store/artists',
            {'q': query.trim(), if (offset > 0) 'offset': '$offset'}),
        token: token);
    return StorePage(
      [
        for (final json in body['artists'] as List<dynamic>)
          StoreArtist.fromJson(json as Map<String, dynamic>),
      ],
      hasMore: body['hasMore'] == true,
    );
  }

  @override
  Future<StorePage<StoreAlbum>> storeAlbums(String? token,
      {String query = '', String? artist, int offset = 0}) async {
    final body = await _send(
        'GET',
        _withQuery('/api/v1/store/albums', {
          'q': query.trim(),
          'artist': artist,
          if (offset > 0) 'offset': '$offset',
        }),
        token: token);
    return StorePage(
      [
        for (final json in body['albums'] as List<dynamic>)
          StoreAlbum.fromJson(json as Map<String, dynamic>),
      ],
      hasMore: body['hasMore'] == true,
    );
  }

  @override
  Future<Track> saveStoreTrack(String token, String id) async {
    final body = await _send(
        'POST', '/api/v1/store/tracks/${Uri.encodeComponent(id)}/save',
        token: token);
    return Track.fromJson(body);
  }

  @override
  Future<void> reportStoreTrack(
      String token, String id, StoreReportReason reason,
      {String? details}) async {
    await _send(
        'POST', '/api/v1/store/tracks/${Uri.encodeComponent(id)}/report',
        token: token,
        body: {
          'reason': reason.wire,
          if (details != null && details.trim().isNotEmpty)
            'details': details.trim(),
        },
        expectBody: false);
  }

  @override
  Future<LikeState> setLike(String token, Track track, bool liked) async {
    final id = Uri.encodeComponent(track.id);
    final body = await _send(
        liked ? 'PUT' : 'DELETE',
        track.fromStore
            ? '/api/v1/store/tracks/$id/like'
            : '/api/v1/tracks/$id/like',
        token: token);
    return LikeState.fromJson(body);
  }

  @override
  Future<ForYou> forYou(String token) async =>
      ForYou.fromJson(await _send('GET', '/api/v1/for-you', token: token));

  @override
  Future<List<Track>> radio(
      String token, List<String> seedIds, List<String> excludeIds) async {
    final body = await _send('POST', '/api/v1/radio', token: token, body: {
      'seeds': seedIds.take(20).toList(),
      'exclude': excludeIds.take(500).toList(),
    });
    return [
      for (final json in body['tracks'] as List<dynamic>? ?? const [])
        Track.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<LikedSong>> likedSongs(String token) async {
    final songs = <LikedSong>[];
    // A few pages at most; the server keeps the newest likes first.
    for (var page = 0; page < 20; page++) {
      final body = await _send(
          'GET', '/api/v1/likes?limit=100&offset=${songs.length}',
          token: token);
      songs.addAll([
        for (final json in body['songs'] as List<dynamic>)
          LikedSong.fromJson(json as Map<String, dynamic>),
      ]);
      if (body['hasMore'] != true) break;
    }
    return songs;
  }

  @override
  Future<PublishState> setPublished(
      String token, String trackId, bool published) async {
    final body = await _send(published ? 'PUT' : 'DELETE',
        '/api/v1/tracks/${Uri.encodeComponent(trackId)}/published',
        token: token);
    if (body['published'] == true) return PublishState.published;
    return switch (body['review']) {
      'pending' => PublishState.pending,
      'rejected' => PublishState.rejected,
      _ => PublishState.private,
    };
  }

  @override
  Future<String> createCollabLink(String token, String playlistId) async {
    final body = await _send(
        'POST', '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/collab',
        token: token);
    return body['collabToken'] as String;
  }

  @override
  Future<void> revokeCollabLink(String token, String playlistId) async {
    await _send(
        'DELETE', '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/collab',
        token: token, expectBody: false);
  }

  @override
  Future<Playlist> joinPlaylist(String token, String collabToken) async {
    final body = await _send(
        'POST', '/api/v1/collab/${Uri.encodeComponent(collabToken)}/join',
        token: token);
    return Playlist.fromJson(body);
  }

  @override
  Future<void> removePlaylistMember(
      String token, String playlistId, String memberId) async {
    await _send(
        'DELETE',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}'
            '/members/${Uri.encodeComponent(memberId)}',
        token: token,
        expectBody: false);
  }

  @override
  Future<void> setPlaylistMemberAdmin(
      String token, String playlistId, String memberId, bool admin) async {
    await _send(
        'PUT',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}'
            '/members/${Uri.encodeComponent(memberId)}/role',
        token: token,
        body: {'role': admin ? 'admin' : 'member'},
        expectBody: false);
  }

  @override
  Future<void> leavePlaylist(String token, String playlistId) async {
    await _send('DELETE',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/membership',
        token: token, expectBody: false);
  }

  @override
  Future<Playlist> getPlaylist(String token, String playlistId) async {
    final body =
        await _send('GET', '/api/v1/playlists/$playlistId', token: token);
    return Playlist.fromJson(body);
  }

  @override
  Future<Playlist> createPlaylist(String token, String name) async {
    final body = await _send('POST', '/api/v1/playlists',
        token: token, body: {'name': name});
    return Playlist.fromJson(body);
  }

  @override
  Future<Playlist> renamePlaylist(String token, String playlistId, String name,
      {String? description}) async {
    final body = await _send('PUT', '/api/v1/playlists/$playlistId',
        token: token,
        body: {
          'name': name,
          if (description != null) 'description': description,
        });
    return Playlist.fromJson(body);
  }

  @override
  Future<Playlist> replacePlaylistTracks(
      String token, String playlistId, List<String> trackIds) async {
    final body = await _send('PUT', '/api/v1/playlists/$playlistId/tracks',
        token: token, body: {'trackIds': trackIds});
    return Playlist.fromJson(body);
  }

  @override
  Future<void> deletePlaylist(String token, String playlistId) async {
    await _send('DELETE', '/api/v1/playlists/$playlistId',
        token: token, expectBody: false);
  }

  @override
  Future<List<MessengerBot>> listBots(String token) async {
    final body = await _send('GET', '/api/v1/bots', token: token);
    return [
      for (final bot in body['bots'] as List<dynamic>)
        MessengerBot.fromJson(bot as Map<String, dynamic>),
    ];
  }

  @override
  Future<BotLinkCode> createBotLinkCode(String token) async {
    final body = await _send('POST', '/api/v1/bots/link-code', token: token);
    return BotLinkCode.fromJson(body);
  }

  @override
  Future<BotLinkCode> createChannelCode(String token, String playlistId) async {
    final body = await _send(
        'POST',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}'
            '/bot-channels/code',
        token: token);
    return BotLinkCode.fromJson(body);
  }

  @override
  Future<List<SyncedChannel>> listSyncedChannels(
      String token, String playlistId) async {
    final body = await _send('GET',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/bot-channels',
        token: token);
    return [
      for (final channel in body['channels'] as List<dynamic>)
        SyncedChannel.fromJson(channel as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> removeSyncedChannel(
      String token, String playlistId, SyncedChannel channel) async {
    await _send(
        'DELETE',
        '/api/v1/playlists/${Uri.encodeComponent(playlistId)}/bot-channels'
            '/${Uri.encodeComponent(channel.provider)}'
            '/${Uri.encodeComponent(channel.chatId)}',
        token: token,
        expectBody: false);
  }

  @override
  Future<void> sendTrackToBot(
      String token, String provider, String trackId) async {
    await _send('POST', '/api/v1/bots/${Uri.encodeComponent(provider)}/send',
        token: token, body: {'trackId': trackId}, expectBody: false);
  }

  @override
  Future<List<LinkImportCandidate>> previewLink(
      String token, String url) async {
    final body = await _send('POST', '/api/v1/imports/link/preview',
        token: token,
        body: {'url': url},
        requestTimeout: const Duration(seconds: 90));
    return [
      for (final json in body['candidates'] as List<dynamic>)
        LinkImportCandidate.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<LinkImport> importFromLink(String token, String url) async {
    final body = await _send('POST', '/api/v1/imports/link',
        body: {'url': url},
        token: token,
        requestTimeout: const Duration(seconds: 90));
    return LinkImport.fromJson(body);
  }

  @override
  Future<List<LinkImport>> listLinkImports(String token) async {
    final body = await _send('GET', '/api/v1/imports/link', token: token);
    return [
      for (final json in body['imports'] as List<dynamic>)
        LinkImport.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<SpotifyImportResult> importSpotify(String token, String url) async {
    final body = await _send('POST', '/api/v1/imports/spotify',
        body: {'url': url}, token: token);
    return SpotifyImportResult.fromJson(body);
  }

  @override
  Future<List<Track>> listHistory(String token, {int? limit}) async {
    final body = await _send('GET',
        limit == null ? '/api/v1/history' : '/api/v1/history?limit=$limit',
        token: token);
    return [
      for (final entry in body['entries'] as List<dynamic>)
        Track.fromJson(
          (entry as Map<String, dynamic>)['track'] as Map<String, dynamic>,
          viaPlaylist: entry['playlistId'] as String?,
        ),
    ];
  }

  @override
  Future<void> recordPlay(String token, String trackId,
      {String? playlistId}) async {
    await _send('POST', '/api/v1/history',
        token: token,
        body: {
          'trackId': trackId,
          if (playlistId != null) 'playlistId': playlistId,
        },
        expectBody: false);
  }

  @override
  Future<void> clearHistory(String token) async {
    await _send('DELETE', '/api/v1/history', token: token, expectBody: false);
  }

  @override
  Future<Map<String, dynamic>> transcription(String token, String trackId,
      {bool start = false, String? language, bool regenerate = false}) {
    final path = '/api/v1/tracks/${Uri.encodeComponent(trackId)}/transcription';
    final options = Uri(queryParameters: {
      if (language != null) 'language': language,
      if (regenerate) 'regenerate': 'true',
    });
    return _send(start ? 'POST' : 'GET',
        start && options.query.isNotEmpty ? '$path?${options.query}' : path,
        token: token);
  }

  @override
  Future<TrackLyrics> trackLyrics(String? token, Track track,
      {Duration? duration}) async {
    final id = Uri.encodeComponent(track.id);
    final shareToken = track.sharedVia;
    final playlistId = track.viaPlaylist;
    final path = shareToken != null
        ? '/api/v1/shared-playlists/${Uri.encodeComponent(shareToken)}'
            '/tracks/$id/lyrics'
        : playlistId != null
            ? '/api/v1/playlists/${Uri.encodeComponent(playlistId)}'
                '/tracks/$id/lyrics'
            : '/api/v1/tracks/$id/lyrics';
    final query = duration == null || duration <= Duration.zero
        ? ''
        : '?durationMs=${duration.inMilliseconds}';
    // The server may try LRCLIB's exact lookup and then its search, which
    // together can take longer than an ordinary request (#233).
    final body = await _send('GET', '$path$query',
        token: token, requestTimeout: lyricsTimeout);
    return TrackLyrics.fromJson(body);
  }

  @override
  Future<List<LyricsMatch>> lyricsCandidates(String token, String trackId,
      {String query = ''}) async {
    final search = query.trim().isEmpty
        ? ''
        : '?q=${Uri.encodeQueryComponent(query.trim())}';
    final body = await _send('GET',
        '/api/v1/tracks/${Uri.encodeComponent(trackId)}/lyrics/candidates$search',
        token: token);
    return [
      for (final json in body['candidates'] as List<dynamic>)
        LyricsMatch.fromJson(json as Map<String, dynamic>),
    ];
  }

  @override
  Future<TrackLyrics> chooseLyrics(
      String token, String trackId, int lrclibId) async {
    final body = await _send(
        'PUT', '/api/v1/tracks/${Uri.encodeComponent(trackId)}/lyrics',
        token: token, body: {'lrclibId': lrclibId});
    return TrackLyrics.fromJson(body);
  }

  /// Snippets are larger than JSON calls and fingerprinting takes a moment.
  static const _identifyTimeout = Duration(seconds: 45);

  @override
  Future<SongMatch?> identifySong(String? token, Uint8List wav) async {
    final request = http.Request('POST', baseUri.resolve('/api/v1/identify'))
      ..headers['Content-Type'] = 'audio/wav'
      ..bodyBytes = wav;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    final response = await http.Response.fromStream(
      await _httpClient.send(request).timeout(_identifyTimeout),
    );
    final decoded = _decode(response.body);
    if (response.statusCode != 200 || decoded == null) {
      final code = decoded?['error'];
      throw ApiException(
        'Server returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
        code: code is String ? code : null,
        details: decoded ?? const {},
      );
    }
    return decoded['status'] == 'found' ? SongMatch.fromJson(decoded) : null;
  }

  @override
  Future<Track> saveIdentifiedSong(String token, SongMatch match) async {
    final track = match.track;
    if (match.source == SongMatchSource.store) {
      return saveStoreTrack(token, track.id);
    }
    final body =
        await _send('POST', '/api/v1/identify/save', token: token, body: {
      'trackId': track.id,
      if (track.sharedVia != null) 'shareToken': track.sharedVia,
      if (track.sharedVia == null) 'playlistId': track.viaPlaylist,
    });
    return Track.fromJson(body);
  }

  @override
  Future<List<ProfileReport>> listProfileReports(String token) async {
    final body =
        await _send('GET', '/api/v1/admin/profile-reports', token: token);
    return [
      for (final r in body['reports'] as List? ?? const [])
        ProfileReport.fromJson(r as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> resolveProfileReports(String token, String userId,
          {required bool hide}) =>
      _send('PATCH',
          '/api/v1/admin/profile-reports/${Uri.encodeComponent(userId)}',
          token: token, body: {'hide': hide});

  @override
  Future<MyProfile> myProfile(String token) async => MyProfile.fromJson(
      await _send('GET', '/api/v1/me/profile', token: token));

  @override
  Future<MyProfile> updateProfile(
    String token, {
    required String handle,
    required String displayName,
    required String bio,
    required bool public,
    required bool hideActivity,
  }) async =>
      MyProfile.fromJson(
          await _send('PUT', '/api/v1/me/profile', token: token, body: {
        'handle': handle,
        'displayName': displayName,
        'bio': bio,
        'public': public,
        'hideActivity': hideActivity,
      }));

  @override
  Future<MyProfile> setAvatar(String token, Uint8List image) async {
    final request =
        http.Request('PUT', baseUri.resolve('/api/v1/me/profile/avatar'))
          ..headers['Content-Type'] = 'application/octet-stream'
          ..headers['Authorization'] = 'Bearer $token'
          ..bodyBytes = image;
    final response = await http.Response.fromStream(
        await _httpClient.send(request).timeout(_timeout));
    final decoded = _decode(response.body);
    if (response.statusCode != 200 || decoded == null) {
      final code = decoded?['error'];
      throw ApiException('Server returned HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
          code: code is String ? code : null,
          details: decoded ?? const {});
    }
    return MyProfile.fromJson(decoded);
  }

  @override
  Future<void> deleteAvatar(String token) =>
      _send('DELETE', '/api/v1/me/profile/avatar',
          token: token, expectBody: false);

  @override
  Future<PublicProfile> profile(String? token, String handle) async =>
      PublicProfile.fromJson(await _send(
          'GET', '/api/v1/users/${Uri.encodeComponent(handle)}',
          token: token));

  @override
  Future<void> setFollowing(String token, String handle, bool follow) => _send(
      follow ? 'PUT' : 'DELETE',
      '/api/v1/users/${Uri.encodeComponent(handle)}/follow',
      token: token,
      expectBody: false);

  @override
  Future<void> setBlocked(String token, String handle, bool block) => _send(
      block ? 'PUT' : 'DELETE',
      '/api/v1/users/${Uri.encodeComponent(handle)}/block',
      token: token,
      expectBody: false);

  @override
  Future<void> report(String token, String handle, ProfileReportReason reason,
          {String? details}) =>
      _send('POST', '/api/v1/users/${Uri.encodeComponent(handle)}/report',
          token: token,
          body: {
            'reason': reason.code,
            if (details != null && details.trim().isNotEmpty)
              'details': details.trim(),
          },
          expectBody: false);

  @override
  Future<List<({String handle, String displayName})>> blocked(
      String token) async {
    final body = await _send('GET', '/api/v1/me/blocked', token: token);
    return [
      for (final b in body['blocked'] as List? ?? const [])
        (
          handle: (b as Map<String, dynamic>)['handle'] as String,
          displayName: b['displayName'] as String? ?? '',
        ),
    ];
  }

  @override
  Future<FeedPage> feed(String token, {String? before}) async {
    final query =
        before == null ? '' : '?before=${Uri.encodeComponent(before)}';
    final body = await _send('GET', '/api/v1/feed$query', token: token);
    return FeedPage([
      for (final item in body['items'] as List? ?? const [])
        if (FeedItem.fromJson(item as Map<String, dynamic>) case final parsed?)
          parsed,
    ], body['next'] as String?);
  }

  @override
  Uri resolve(String path) => baseUri.resolve(path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    String? token,
    bool expectBody = true,
    Duration? requestTimeout,
  }) async {
    final request = http.Request(method, baseUri.resolve(path));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (token != null) request.headers['Authorization'] = 'Bearer $token';

    final offlineKey = _offlineKey(method, path, token);
    final http.Response response;
    try {
      response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(requestTimeout ?? _timeout);
    } catch (error) {
      network?.reportFailure();
      // Offline: what the server said last time, if it was kept.
      final kept = await _offlineAnswer(offlineKey);
      if (kept != null) return kept;
      if (error is TimeoutException && requestTimeout != null) {
        throw const ApiException('Link import request timed out.',
            code: 'import_timeout');
      }
      rethrow;
    }
    // The proxy answers for a server that is down or restarting.
    if (const {502, 503, 504}.contains(response.statusCode)) {
      network?.reportFailure();
      final kept = await _offlineAnswer(offlineKey);
      if (kept != null) return kept;
    } else {
      network?.reportSuccess();
    }
    final decoded = _decode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final code = decoded?['error'];
      throw ApiException(
        'Server returned HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
        code: code is String ? code : null,
        details: decoded ?? const {},
      );
    }
    // 204 has no body by definition.
    if (!expectBody || response.statusCode == 204) return const {};
    if (decoded == null) {
      throw const ApiException('Server returned an invalid response.');
    }
    if (offlineKey != null) {
      unawaited(offlineCache!.write(offlineKey, response.body));
    }
    return decoded;
  }

  static Map<String, dynamic>? _decode(String body) {
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }
}
