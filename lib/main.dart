import 'package:rhythmo/features/library/presentation/audio_sharing.dart';
import 'dart:async';

import 'package:rhythmo/features/library/data/track_artwork.dart';
import 'package:rhythmo/features/player/data/track_notification_artwork.dart';
import 'package:rhythmo/features/journey/application/listening_journey.dart';
import 'package:flutter/foundation.dart';
import 'package:rhythmo/app/app_preferences.dart';
import 'package:flutter/material.dart';
import 'package:rhythmo/features/playlists/presentation/add_to_playlist.dart';
import 'package:flutter/services.dart';
import 'package:rhythmo/features/link_import/application/link_import_controller.dart';
import 'package:rhythmo/features/link_import/data/link_import.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rhythmo/app/app_configuration.dart';
import 'package:rhythmo/core/accessibility/web_semantics.dart';
import 'package:rhythmo/app/app_theme.dart';
import 'package:rhythmo/app/backend_gate.dart';
import 'package:rhythmo/core/api/api_client.dart';
import 'package:rhythmo/core/network/network_status.dart';
import 'package:rhythmo/core/network/offline_strip.dart';
import 'package:rhythmo/core/offline/offline_outbox.dart';
import 'package:rhythmo/core/offline/offline_playback.dart';
import 'package:rhythmo/core/offline/reconnect_sync.dart';
import 'package:rhythmo/core/offline/response_cache.dart';
import 'package:rhythmo/features/auth/application/auth_controller.dart';
import 'package:rhythmo/features/auth/data/token_store.dart';
import 'package:rhythmo/features/auth/presentation/auth_gate.dart';
import 'package:rhythmo/features/bots/application/bot_link_controller.dart';
import 'package:rhythmo/features/settings/application/storage_request_controller.dart';
import 'package:rhythmo/features/settings/data/storage_request.dart';
import 'package:rhythmo/features/identify/application/identify_controller.dart';
import 'package:rhythmo/features/identify/data/snippet_recorder.dart';
import 'package:rhythmo/features/for_you/application/for_you_controller.dart';
import 'package:rhythmo/features/for_you/data/for_you.dart';
import 'package:rhythmo/features/player/android/home_widget.dart';
import 'package:rhythmo/features/player/android/media_tree.dart';
import 'package:rhythmo/features/library/data/track.dart';
import 'package:rhythmo/features/history/application/recently_played_controller.dart';
import 'package:rhythmo/features/library/application/library_controller.dart';
import 'package:rhythmo/features/library/application/library_sync_controller.dart';
import 'package:rhythmo/features/library/application/local_audio_controller.dart';
import 'package:rhythmo/features/library/data/local_audio_library.dart';
import 'package:rhythmo/features/library/data/local_audio_upload.dart';
import 'package:rhythmo/features/library/data/track_download.dart';
import 'package:rhythmo/features/lyrics/application/lyrics_controller.dart';
import 'package:rhythmo/features/player/application/favorite_tracks.dart';
import 'package:rhythmo/features/player/application/last_playback.dart';
import 'package:rhythmo/features/player/application/media_session.dart';
import 'package:rhythmo/features/player/application/playback_settings.dart';
import 'package:rhythmo/features/player/application/player_controller.dart';
import 'package:rhythmo/features/player/data/audio_cache.dart';
import 'package:rhythmo/features/player/data/audio_engine.dart';
import 'package:rhythmo/features/player/data/equalizer.dart';
import 'package:rhythmo/features/player/data/offline_songs.dart';
import 'package:rhythmo/features/player/presentation/player_shortcuts.dart';
import 'package:rhythmo/features/playlists/application/playlists_controller.dart';
import 'package:rhythmo/features/playlists/data/device_playlist_store.dart';
import 'package:rhythmo/features/playlists/presentation/shared_playlist_screen.dart';
import 'package:rhythmo/features/social/presentation/social_scope.dart';
import 'package:rhythmo/features/store/presentation/store_screen.dart';
import 'package:rhythmo/features/settings/application/cache_controller.dart';
import 'package:rhythmo/features/upload/application/upload_controller.dart';
import 'package:rhythmo/features/upload/data/audio_picker.dart';
import 'package:rhythmo/features/upload/data/storage_uploader.dart';
import 'package:rhythmo/features/store/application/store_controller.dart';
import 'package:rhythmo/features/store/data/store_catalog.dart';
import 'package:rhythmo/features/likes/data/likes.dart';
import 'package:rhythmo/features/notifications/application/notifications_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) await BrowserContextMenu.disableContextMenu();
  keepWebSemanticsOn();
  final mediaSession = await startMediaSession();
  await AppConfiguration.loadLaunchLink();
  runApp(ProviderScope(child: RhythmoApp(mediaSession: mediaSession)));
}

class RhythmoApp extends StatefulWidget {
  final AppPreferencesStore? appPreferencesStore;
  const RhythmoApp({
    super.key,
    this.healthCheck,
    this.authApi,
    this.tokenStore,
    this.tracksApi,
    this.playlistsApi,
    this.botsApi,
    this.storageRequestApi,
    this.linkImportsApi,
    this.identifyApi,
    this.storeApi,
    this.notificationsApi,
    this.likesApi,
    this.snippetRecorder,
    this.historyApi,
    this.lyricsApi,
    this.uploader,
    this.picker,
    this.audioEngine,
    this.audioCache,
    this.localAudioLibrary,
    this.localAudioUpload,
    this.trackDownloader,
    this.favoritesStore,
    this.playbackSettingsStore,
    this.lastPlaybackStore,
    this.mediaSession,
    this.appPreferencesStore,
    this.offlineCache,
  });

  /// Where server answers are kept for offline use; the device by default.
  final ResponseCache? offlineCache;

  /// Test overrides; by default these talk to [AppConfiguration.apiBaseUri]
  /// and the real device.
  final Future<void> Function()? healthCheck;
  final AuthApi? authApi;
  final TokenStore? tokenStore;
  final TracksApi? tracksApi;
  final PlaylistsApi? playlistsApi;
  final BotsApi? botsApi;
  final StorageRequestApi? storageRequestApi;
  final LinkImportsApi? linkImportsApi;
  final IdentifyApi? identifyApi;
  final StoreApi? storeApi;
  final NotificationsApi? notificationsApi;
  final LikesApi? likesApi;
  final SnippetRecorder? snippetRecorder;
  final HistoryApi? historyApi;
  final LyricsApi? lyricsApi;
  final StorageUploader? uploader;
  final AudioPicker? picker;
  final AudioEngine? audioEngine;
  final AudioCache? audioCache;
  final LocalAudioLibrary? localAudioLibrary;
  final LocalAudioUploadSource? localAudioUpload;
  final TrackDownloader? trackDownloader;
  final FavoritesStore? favoritesStore;
  final PlaybackSettingsStore? playbackSettingsStore;
  final LastPlaybackStore? lastPlaybackStore;

  /// System media controls; null in tests and where they are unavailable.
  final RhythmoAudioHandler? mediaSession;

  @override
  State<RhythmoApp> createState() => _RhythmoAppState();
}

class _RhythmoAppState extends State<RhythmoApp> {
  /// Whether the server answers; the app keeps working offline.
  late final NetworkStatus _network = NetworkStatus(
      // A closure: the API client is built with this status itself.
      probe: () async {
    await (widget.healthCheck ?? _apiClient?.checkHealth)?.call();
  });

  late final ApiClient? _apiClient = AppConfiguration.apiBaseUri == null
      ? null
      : ApiClient(AppConfiguration.apiBaseUri!,
          offlineCache: _offlineStore, network: _network);

  late final ResponseCache _offlineStore =
      widget.offlineCache ?? createResponseCache();

  /// Likes and playlist changes made offline, sent once back online.
  late final OfflineOutbox _outbox =
      OfflineOutbox(store: _offlineStore, account: () => _auth?.user?.id);
  late final AuthApi? _authApi = widget.authApi ?? _apiClient;
  late final AuthController? _auth = _authApi == null
      ? null
      : AuthController(
          api: _authApi,
          tokenStore: widget.tokenStore ?? SecureTokenStore(),
        );

  late final TracksApi? _tracksApi = widget.tracksApi ?? _apiClient;
  late final PlaylistsApi? _playlistsApi = widget.playlistsApi ??
      _apiClient ??
      (_tracksApi is PlaylistsApi ? _tracksApi as PlaylistsApi : null);
  late final PlaylistsController? _playlists = _playlistsApi == null
      ? null
      : PlaylistsController(
          api: _playlistsApi,
          accountId: () => _auth?.user?.id,
          deviceStore: SecureDevicePlaylistStore(),
          localStore: SecureLocalPlaylistStore(),
          subscriptions: _notificationsApi,
          channels: _apiClient,
          outbox: _outbox,
          token: () => _auth?.token,
          isAdmin: () => _auth?.user?.isAdmin ?? false);

  late final NotificationsApi? _notificationsApi = widget.notificationsApi ??
      _apiClient ??
      (_playlistsApi is NotificationsApi
          ? _playlistsApi as NotificationsApi
          : null);
  late final NotificationsController? _notifications = _notificationsApi == null
      ? null
      : NotificationsController(
          api: _notificationsApi, token: () => _auth?.token);

  late final BotsApi? _botsApi = widget.botsApi ?? _apiClient;
  late final BotLinkController? _botLinks = _botsApi == null
      ? null
      : BotLinkController(api: _botsApi, token: () => _auth?.token);

  late final StorageRequestApi? _storageRequestApi =
      widget.storageRequestApi ?? _apiClient;
  late final StorageRequestController? _storageRequests =
      _storageRequestApi == null
          ? null
          : StorageRequestController(
              api: _storageRequestApi, token: () => _auth?.token);

  late final LinkImportsApi? _linkImportsApi =
      widget.linkImportsApi ?? _apiClient;
  late final LinkImportController? _linkImports = _linkImportsApi == null
      ? null
      : LinkImportController(api: _linkImportsApi, token: () => _auth?.token);

  late final IdentifyApi? _identifyApi = widget.identifyApi ?? _apiClient;
  late final IdentifyController? _identify = _identifyApi == null
      ? null
      : IdentifyController(
          api: _identifyApi,
          recorder: widget.snippetRecorder ?? MicSnippetRecorder(),
          token: () => _auth?.token,
          // A song added from a playlist shows up in the library.
          onSaved: () async => _library?.load(),
        );

  late final StoreApi? _storeApi = widget.storeApi ?? _apiClient;
  late final StoreController? _store = _storeApi == null
      ? null
      : StoreController(
          api: _storeApi,
          token: () => _auth?.token,
          // A song added from the store shows up in the library.
          downloadToDevice:
              _sync?.downloadsToDevice == true ? _sync!.download : null,
          onSaved: () async => _library?.load(),
        );

  late final HistoryApi? _historyApi = widget.historyApi ??
      _apiClient ??
      (_tracksApi is HistoryApi ? _tracksApi as HistoryApi : null);
  late final RecentlyPlayedController? _recent = _historyApi == null
      ? null
      : RecentlyPlayedController(api: _historyApi, token: () => _auth?.token);

  late final ForYouApi? _forYouApi = _apiClient;
  late final ForYouController? _forYou = _forYouApi == null
      ? null
      : ForYouController(
          api: _forYouApi,
          token: () => _auth?.token,
          library: () => _library?.tracks ?? const [],
        );

  late final LyricsApi? _lyricsApi = widget.lyricsApi ??
      _apiClient ??
      (_tracksApi is LyricsApi ? _tracksApi as LyricsApi : null);
  late final LyricsController? _lyrics = _lyricsApi == null
      ? null
      : LyricsController(api: _lyricsApi, token: () => _auth?.token);

  late final UploadController? _uploads = _tracksApi == null
      ? null
      : UploadController(
          api: _tracksApi,
          uploader: widget.uploader ?? DioStorageUploader(),
          token: () => _auth?.token,
        );

  late final LibraryController? _library = _tracksApi == null
      ? null
      : LibraryController(
          api: _tracksApi,
          token: () => _auth?.token,
          likes: widget.likesApi ?? _apiClient,
          outbox: _outbox,
        );

  late final _artwork = TrackArtworkController((track) {
    if (track.isLocal) return TrackArtworkController.local(track);
    return _apiClient?.trackArtwork(_auth?.token, track) ?? Future.value(null);
  });

  final ListeningJourney _journey = ListeningJourney();

  String? _artworkToken;

  void _selectJourneyAccount() {
    _journey.selectAccount(_auth?.user?.id);
    final token = _auth?.token;
    if (_artworkToken != token) {
      _artworkToken = token;
      _artwork.clear();
    }
  }

  // One cache shared by playback and the Settings screen.
  late final AudioCache _audioCache = widget.audioCache ?? createAudioCache();

  /// Public profiles and following (#228): needs the server, playlists
  /// to open and a player to play them.
  late final Social? _social = switch ((_apiClient, _playlists, _player)) {
    (final api?, final playlists?, final player?) => Social(
        api: api,
        token: () => _auth?.token,
        openPlaylist: (context, shareToken) =>
            Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SharedPlaylistScreen(
              shareToken: shareToken, controller: playlists, player: player),
        )),
        openSong: switch (_store) {
          final store? => (context, entryId) =>
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => StoreScreen(
                    controller: store, player: player, openSongId: entryId),
              )),
          null => null,
        },
      ),
    _ => null,
  };

  late final PlayerController? _player = _tracksApi == null
      ? null
      : (PlayerController(
          api: _tracksApi,
          engine: widget.audioEngine ?? JustAudioEngine(cache: _audioCache),
          // Songs kept whole on the device play without a link, offline too.
          isCached: _audioCache.hasComplete,
          token: () => _auth?.token,
          favorites: FavoriteTracks(
            store: widget.favoritesStore ?? SecureFavoritesStore(),
            // Likes live on the server once signed in (#284).
            api: widget.likesApi ?? _apiClient,
            token: () => _auth?.token,
            outbox: _outbox,
          )..load(),
          settingsStore:
              widget.playbackSettingsStore ?? SecurePlaybackSettingsStore(),
          equalizerStore: widget.audioEngine == null
              ? SecureEqualizerStore()
              : MemoryEqualizerStore(),
          // The mini player shows what was playing when the app was closed.
          lastPlaybackStore:
              widget.lastPlaybackStore ?? SecureLastPlaybackStore(),
          // A real listen goes into the recently played history.
          journey: _journey,
          onListened: (track) => _recent?.record(track),
          lyrics: _lyrics,
        )
        // Radio carries on from the listener's own library (#226).
        ..radioSource = _forYou?.radio
        ..loadSettings());

  late final LocalAudioController _localAudio = LocalAudioController(
    widget.localAudioLibrary ?? createLocalAudioLibrary(),
  );

  late final LibrarySyncController? _sync = _uploads == null
      ? null
      : LibrarySyncController(
          uploads: _uploads,
          uploadSource:
              widget.localAudioUpload ?? createLocalAudioUploadSource(),
          onLinked: _localAudio.rememberCloudCopy,
          onUploaded: () async {
            await _library?.load();
          },
          api: _tracksApi!,
          token: () => _auth?.token,
          downloader: widget.trackDownloader ?? createTrackDownloader(),
          // A saved download appears among the device's music.
          onDownloaded: () async {
            _offlinePlayback.invalidate();
            await _localAudio.load();
          },
        );

  /// «ذخیره برای آفلاین» in the browser; null where the audio cache
  /// already keeps played songs.
  /// Which songs play while offline, for dimming the others.
  late final OfflinePlayback _offlinePlayback =
      OfflinePlayback(network: _network, isCached: _audioCache.hasComplete);

  late final OfflineSongs? _offlineSongs = switch ((_audioCache, _player)) {
    (final OfflineSongStore store, final PlayerController player) =>
      OfflineSongs(
          store: store,
          link: player.linkFor,
          onStorageChanged: _offlinePlayback.invalidate)
        ..load(),
    _ => null,
  };

  late final CacheController _cache = CacheController(
    cache: _audioCache,
    playing: () => _player?.track?.id,
    onCleared: () {
      _offlinePlayback.invalidate();
      unawaited(_offlineSongs?.load());
    },
  );

  late final _preferences =
      AppPreferencesController(store: widget.appPreferencesStore);

  @override
  void initState() {
    super.initState();
    _auth?.addListener(_selectJourneyAccount);
    _auth?.addListener(_onAuthChanged);
    _network.addListener(_onNetworkChanged);
    _selectJourneyAccount();
    _preferences.load();
    final player = _player;
    if (player != null) {
      player.restoreLastPlayback();
      Future<Uri?> artworkFor(Track track) async {
        final bytes = await _artwork.load(track);
        return bytes == null ? null : trackNotificationArtwork(bytes);
      }

      widget.mediaSession
        ?..attach(player, artworkFor: artworkFor)
        // Android Auto browses the account's music (#227).
        ..library = () => MediaLibrary(
              tracks: _library?.tracks ?? const [],
              recent: _recent?.tracks ?? const [],
              playlists: _playlists?.playlists ?? const [],
            );
      // The home-screen widget follows the player (#227).
      if (HomeScreenWidget.supported) {
        _homeWidget = HomeScreenWidget(coverFor: artworkFor)..attach(player);
      }
    }
  }

  AuthStatus? _authStatus;

  HomeScreenWidget? _homeWidget;

  /// Nothing of an account stays on the device after it signs out.
  void _onAuthChanged() {
    final status = _auth?.status;
    if (status == AuthStatus.signedOut && _authStatus == AuthStatus.signedIn) {
      _apiClient?.forgetOffline();
    }
    // Changes left from an earlier offline session go out on sign-in.
    if (status == AuthStatus.signedIn &&
        _authStatus != AuthStatus.signedIn &&
        _network.online) {
      _sendOfflineChanges();
    }
    _authStatus = status;
  }

  Future<void> _sendOfflineChanges() => _outbox.flush((action) async {
        if (await _player?.favorites.sendPending(action) ?? false) return;
        if (await _library?.sendPending(action) ?? false) return;
        await _playlists?.sendPending(action);
      });

  late final _reconnectSync = ReconnectSync(
    revalidate: () async {
      await _auth?.revalidate();
    },
    flush: _sendOfflineChanges,
    refresh: () {
      _library?.load();
      _playlists?.load();
      _player?.favorites.refresh();
      _sync?.retryOffline();
    },
  );

  void _onNetworkChanged() {
    unawaited(_reconnectSync.networkChanged(_network.online));
  }

  @override
  void dispose() {
    _homeWidget?.detach();
    _auth?.removeListener(_selectJourneyAccount);
    _auth?.removeListener(_onAuthChanged);
    _network.removeListener(_onNetworkChanged);
    _offlinePlayback.dispose();
    _network.dispose();
    _artwork.dispose();
    _journey.dispose();
    _preferences.dispose();
    _player?.dispose();
    _auth?.dispose();
    _sync?.dispose();
    _uploads?.dispose();
    _library?.dispose();
    _playlists?.dispose();
    _recent?.dispose();
    _lyrics?.dispose();
    _botLinks?.dispose();
    _storageRequests?.dispose();
    _linkImports?.dispose();
    _identify?.dispose();
    _store?.dispose();
    _localAudio.dispose();
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppPreferencesScope(
      controller: _preferences,
      child: ListenableBuilder(
        listenable: _preferences,
        builder: (context, _) => MaterialApp(
          // The browser tab's title, and the name in Android's recent apps.
          title: 'ریتمو',
          builder: (context, child) {
            final page = AudioSharingScope(
                sync: _sync,
                child: TrackArtworkScope(
                  controller: _artwork,
                  child: OfflinePlaybackScope(
                    playback: _offlinePlayback,
                    child: OfflineStrip(
                      network: _network,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ));
            // Screens pushed over everything, like the full-screen player,
            // still reach the listener's playlists.
            final withSongs = switch (_offlineSongs) {
              final songs? => OfflineSongsScope(songs: songs, child: page),
              null => page,
            };
            final withSocial = switch (_social) {
              final social? => SocialScope(social: social, child: withSongs),
              null => withSongs,
            };
            final withPlaylists = switch (_playlists) {
              final playlists? =>
                PlaylistsScope(controller: playlists, child: withSocial),
              null => withSocial,
            };
            return switch (_player) {
              final player? =>
                PlayerShortcuts(player: player, child: withPlaylists),
              null => withPlaylists,
            };
          },
          debugShowCheckedModeBanner: false,
          // The UI is Persian only: right-to-left layout and Persian Material
          // strings (tooltips, dialogs), whatever the device language is.
          locale: const Locale('fa'),
          supportedLocales: const [Locale('fa')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: RhythmoTheme.light(),
          darkTheme: RhythmoTheme.dark(),
          themeMode: _preferences.value.themeMode,
          home: _WebEdgeInsets(
            child: BackendGate(
              network: _network,
              healthCheck: widget.healthCheck ?? _apiClient?.checkHealth,
              child: _auth == null ||
                      _uploads == null ||
                      _sync == null ||
                      _library == null ||
                      _player == null
                  ? const SizedBox.shrink()
                  : AuthGate(
                      controller: _auth,
                      adminApi: _apiClient,
                      player: _player,
                      library: _library,
                      playlists: _playlists,
                      recent: _recent,
                      forYou: _forYou,
                      localAudio: _localAudio,
                      uploads: _uploads,
                      sync: _sync,
                      cache: _cache,
                      botLinks: _botLinks,
                      storageRequests: _storageRequests,
                      linkImports: _linkImports,
                      identify: _identify,
                      store: _store,
                      notifications: _notifications,
                      picker: widget.picker ?? FilePickerAudioPicker(),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WebEdgeInsets extends StatelessWidget {
  const _WebEdgeInsets({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontal = switch (width) {
          >= 1200 => 32.0,
          >= 720 => 24.0,
          _ => 0.0,
        };
        if (horizontal == 0) return child;
        return ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal),
            child: child,
          ),
        );
      },
    );
  }
}
