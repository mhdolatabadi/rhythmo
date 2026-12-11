import 'package:rhythmo/features/library/data/cover_picker.dart';
import 'package:rhythmo/features/library/data/track_metadata.dart';
import 'package:rhythmo/features/library/data/track_artwork.dart';
import 'package:rhythmo/features/journey/presentation/journey_widgets.dart';
import 'package:rhythmo/core/offline/offline_playback.dart';
import 'package:rhythmo/core/persian_digits.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rhythmo/core/design/design.dart';
import 'package:rhythmo/app/app_preferences.dart';
import 'package:flutter/services.dart';
import 'package:rhythmo/core/widgets/rhythmo_icons.dart';
import 'package:rhythmo/core/widgets/rhythmo_brand.dart';
import 'package:rhythmo/app/app_configuration.dart';
import 'package:rhythmo/core/search_text.dart';
import 'package:rhythmo/features/auth/presentation/email_verification_screen.dart';
import 'package:rhythmo/features/for_you/application/for_you_controller.dart';
import 'package:rhythmo/features/history/application/recently_played_controller.dart';
import 'package:rhythmo/features/library/application/library_controller.dart';
import 'package:rhythmo/features/library/application/library_entries.dart';
import 'package:rhythmo/features/library/application/library_sync_controller.dart';
import 'package:rhythmo/features/library/application/recent_searches.dart';
import 'package:rhythmo/features/library/application/metadata_suggestions.dart';
import 'package:rhythmo/features/link_import/application/link_import_controller.dart';
import 'package:rhythmo/features/link_import/presentation/link_import_dialog.dart';
import 'package:rhythmo/features/library/application/track_groups.dart';
import 'package:rhythmo/features/library/application/track_sort.dart';
import 'package:rhythmo/features/library/application/local_audio_controller.dart';
import 'package:rhythmo/features/library/data/track.dart';
import 'package:rhythmo/features/library/presentation/home_view.dart';
import 'package:rhythmo/features/social/presentation/friends_feed_screen.dart';
import 'package:rhythmo/features/social/presentation/social_scope.dart';
import 'package:rhythmo/features/library/presentation/rhythmo_dock.dart';
import 'package:rhythmo/features/library/presentation/track_metadata_editor.dart';
import 'package:rhythmo/features/player/application/favorite_tracks.dart';
import 'package:rhythmo/features/player/data/offline_songs.dart';
import 'package:rhythmo/features/player/application/player_controller.dart';
import 'package:rhythmo/features/player/presentation/mini_player.dart';
import 'package:rhythmo/features/playlists/presentation/shared_playlist_screen.dart';
import 'package:rhythmo/features/playlists/application/playlists_controller.dart';
import 'package:rhythmo/features/playlists/data/playlist.dart';
import 'package:rhythmo/features/playlists/application/device_playlist_import.dart';
import 'package:rhythmo/features/playlists/data/device_playlist_source.dart';
import 'package:rhythmo/features/playlists/presentation/device_playlist_import_dialog.dart';
import 'package:rhythmo/features/playlists/presentation/add_to_playlist.dart';
import 'package:rhythmo/features/playlists/presentation/playlists_screen.dart';
import 'package:rhythmo/features/playlists/presentation/popular_playlists_screen.dart';
import 'package:rhythmo/features/store/presentation/store_screen.dart';
import 'package:rhythmo/features/store/presentation/store_carousel.dart';
import 'package:rhythmo/features/store/data/store_catalog.dart';
import 'package:rhythmo/features/bots/application/bot_link_controller.dart';
import 'package:rhythmo/features/settings/application/storage_request_controller.dart';
import 'package:rhythmo/features/bots/data/messenger_bot.dart';
import 'package:rhythmo/features/identify/application/identify_controller.dart';
import 'package:rhythmo/features/identify/presentation/identify_screen.dart';
import 'package:rhythmo/features/settings/application/cache_controller.dart';
import 'package:rhythmo/features/settings/presentation/settings_screen.dart';
import 'package:rhythmo/features/upload/application/upload_controller.dart';
import 'package:rhythmo/features/upload/data/audio_picker.dart';
import 'package:rhythmo/features/upload/presentation/upload_status_card.dart';
import 'package:rhythmo/features/store/application/store_controller.dart';
import 'package:rhythmo/features/notifications/application/notifications_controller.dart';
import 'package:rhythmo/features/notifications/presentation/notifications_screen.dart';

Future<void> _playLibraryTracks(
  BuildContext context,
  PlayerController player,
  List<Track> tracks, {
  bool shuffle = false,
  VoidCallback? onReady,
}) async {
  if (tracks.isEmpty) return;
  final offline = OfflinePlaybackScope.maybeOf(context);
  final playable =
      offline?.offline == true ? await offline!.playableTracks(tracks) : tracks;
  if (!context.mounted) return;
  if (playable.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content:
          Text('آهنگی برای پخش بدون اینترنت آماده نیست. اینترنت را وصل کن.'),
    ));
    return;
  }
  onReady?.call();
  if (shuffle) {
    await player.playShuffled(playable);
  } else {
    await player.playFrom(playable, 0);
  }
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    this.onFeedback,
    required this.email,
    this.displayName = '',
    this.onSetDisplayName,
    this.verified = false,
    this.onVerifyEmail,
    this.onAdmin,
    required this.onLogout,
    this.onDeleteAccount,
    this.onSignOutEverywhere,
    required this.library,
    this.playlists,
    required this.localAudio,
    required this.uploads,
    required this.sync,
    required this.cache,
    this.botLinks,
    this.storageRequests,
    this.linkImports,
    this.identify,
    this.store,
    this.notifications,
    required this.picker,
    required this.player,
    this.recent,
    this.forYou,
    this.recentSearches,
    this.devicePlaylists,
    this.devicePlaylistOffers,
  });

  final VoidCallback? onFeedback;
  final String email;

  /// The public name shown on public playlists; empty when none is set.
  final String displayName;

  /// Saves a new public name; null hides the option.
  final Future<void> Function(String name)? onSetDisplayName;
  final bool verified;

  /// Opens email verification; set while the account's email is not
  /// verified, which shows a reminder above the tracks.
  final VoidCallback? onVerifyEmail;
  final VoidCallback? onAdmin;
  final VoidCallback onLogout;

  /// Deletes the account after checking [password]; null hides the option.
  final Future<void> Function(String password)? onDeleteAccount;

  /// Signs the account out on every other device; null hides the option.
  final Future<void> Function()? onSignOutEverywhere;
  final LibraryController library;
  final PlaylistsController? playlists;
  final LocalAudioController localAudio;
  final PlayerController player;
  final UploadController uploads;
  final LibrarySyncController sync;
  final CacheController cache;
  final BotLinkController? botLinks;

  /// Asking for more cloud storage; null hides it.
  final StorageRequestController? storageRequests;

  /// Adds music from song pages and audio links; null hides the action.
  final LinkImportController? linkImports;

  /// «این آهنگ چیه؟»; null hides the action.
  final IdentifyController? identify;

  /// The public store; null hides it.
  final StoreController? store;

  /// Notices from subscribed public playlists; null hides the bell.
  final NotificationsController? notifications;
  final AudioPicker picker;

  /// The account's recently played tracks; null hides them.
  final RecentlyPlayedController? recent;

  /// «برای تو» on «خانه» (#226); null hides it.
  final ForYouController? forYou;

  /// The searches run from the search screen; kept in secure storage
  /// when null.
  final RecentSearchesController? recentSearches;

  /// Samsung Music's and other players' playlists on the device; the
  /// device's own by default.
  final DevicePlaylistSource? devicePlaylists;

  /// Which of them were offered already; kept in secure storage when null.
  final DevicePlaylistOfferStore? devicePlaylistOffers;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with TickerProviderStateMixin {
  UploadPhase _lastPhase = UploadPhase.idle;

  late TabController _tabs;
  List<LibraryTab> _visibleTabs = [];

  /// The dock's selection; the app opens on the library.
  DockDestination _destination = DockDestination.library;
  late final RecentSearchesController _recentSearches =
      widget.recentSearches ?? RecentSearchesController();

  void _configureTabs() {
    final settings =
        AppPreferencesScope.maybeOf(context)?.value ?? const AppPreferences();
    final visible = settings.order
        .where((tab) =>
            !settings.hidden.contains(tab) &&
            (tab != LibraryTab.playlists || widget.playlists != null) &&
            (tab != LibraryTab.newOnDevice || widget.localAudio.supported))
        .toList();
    if (visible.length == _visibleTabs.length &&
        List.generate(visible.length, (i) => visible[i] == _visibleTabs[i])
            .every((same) => same)) {
      return;
    }
    LibraryTab? active;
    if (_visibleTabs.isNotEmpty) {
      active = _visibleTabs[_tabs.index];
      _tabs.removeListener(_onTabChanged);
      _tabs.dispose();
    }
    _visibleTabs = visible;
    final index = active == null ? 0 : visible.indexOf(active);
    _tabs = TabController(
        length: visible.length,
        initialIndex: index < 0 ? 0 : index,
        vsync: this)
      ..addListener(_onTabChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configureTabs();
  }

  @override
  void didUpdateWidget(covariant LibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _configureTabs();
  }

  /// Once nothing is being imported any more, finds out how this
  /// session's link imports ended.
  void _onLibraryChanged() {
    final links = widget.linkImports;
    if (links != null &&
        links.hasPending &&
        widget.library.importsInProgress == 0) {
      links.refresh();
    }
  }

  Future<void> _showAddMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              minVerticalPadding: 16,
              leading: const Icon(RhythmoIcons.uploadSimple),
              title: const Text('افزودن از فایل'),
              enabled: !widget.uploads.isBusy,
              onTap: widget.uploads.isBusy
                  ? null
                  : () => Navigator.pop(context, 'file'),
            ),
            if (widget.linkImports != null)
              ListTile(
                minVerticalPadding: 16,
                leading: const Icon(RhythmoIcons.link),
                title: const Text('افزودن از لینک'),
                onTap: () => Navigator.pop(context, 'link'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'file') await _pickAndUpload();
    if (choice == 'link') await _importFromLink();
  }

  Future<void> _importFromLink() async {
    final links = widget.linkImports;
    if (links == null) return;
    final message = await showLinkImportDialog(context, controller: links);
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    // Shows the import in progress and follows it until it is done, and a
    // playlist a Spotify link made.
    await Future.wait([
      widget.library.load(),
      if (widget.playlists case final playlists?) playlists.load(),
    ]);
  }

  void _onTabChanged() {
    // The add-music button belongs to the tracks tab.
    if (!_tabs.indexIsChanging) setState(() {});
  }

  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<SyncOperation> _syncFinished;

  late final DevicePlaylistImporter? _devicePlaylists = widget.playlists == null
      ? null
      : DevicePlaylistImporter(
          source: widget.devicePlaylists ?? createDevicePlaylistSource(),
          playlists: widget.playlists!,
          offers: widget.devicePlaylistOffers,
        );

  /// Whether this start already looked for device playlists to offer.
  bool _devicePlaylistsChecked = false;

  /// Once the device's music is readable, offers its playlists that were
  /// not offered before.
  Future<void> _onLocalAudioChanged() async {
    final importer = _devicePlaylists;
    if (_devicePlaylistsChecked ||
        importer == null ||
        !importer.supported ||
        widget.localAudio.status != LocalAudioViewStatus.loaded) {
      return;
    }
    _devicePlaylistsChecked = true;
    final found = await importer.toOffer();
    if (found.isEmpty || !mounted) return;
    await _offerDevicePlaylists(importer, found);
  }

  Future<void> _offerDevicePlaylists(
      DevicePlaylistImporter importer, List<DevicePlaylist> found) async {
    await offerDevicePlaylistImport(
      context,
      importer: importer,
      found: found,
      existingNames: {
        for (final playlist in widget.playlists!.playlists)
          playlist.name.trim(),
      },
      cloud: () => widget.library.tracks,
      device: () => widget.localAudio.tracks,
    );
  }

  /// «وارد کردن از گوشی» in the playlists tab: every device playlist, even
  /// those offered before.
  Future<void> _importDevicePlaylists() async {
    final importer = _devicePlaylists;
    if (importer == null) return;
    if (widget.localAudio.status != LocalAudioViewStatus.loaded) {
      // Asks for the music permission first, as the library does.
      await widget.localAudio.load();
    }
    final found = await importer.available();
    if (!mounted) return;
    if (found.isEmpty) {
      await showNoDevicePlaylists(context);
      return;
    }
    await _offerDevicePlaylists(importer, found);
  }

  @override
  void initState() {
    super.initState();
    _syncFinished = widget.sync.finished.listen(_onSyncFinished);
    // Coming back from Bale or Telegram, show what was sent to the bot.
    _lifecycle = AppLifecycleListener(onResume: () {
      widget.library.load();
      widget.botLinks?.load();
      // What was played on another device meanwhile.
      widget.recent?.load();
      widget.forYou?.load();
    });
    widget.library.load();
    widget.botLinks?.load();
    widget.recent?.load();
    widget.forYou?.load();
    widget.notifications?.startPolling();
    // «خانه» shows the newest of them (#447).
    widget.notifications?.load();
    _recentSearches.load();
    widget.library.addListener(_onLibraryChanged);
    widget.localAudio.addListener(_onLocalAudioChanged);
    if (widget.localAudio.supported) widget.localAudio.load();
    // Opened from a shared playlist link: show it once signed in.
    final shareToken = AppConfiguration.takeInitialShareToken();
    final playlists = widget.playlists;
    if (shareToken != null && playlists != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SharedPlaylistScreen(
            shareToken: shareToken,
            controller: playlists,
            player: widget.player,
            onSaved: widget.library.load,
          ),
        ));
      });
    }
    // Opened from one of the launcher's shortcuts (#227).
    switch (AppConfiguration.takeShortcut()) {
      case AppShortcut.shuffle:
        _shuffleWhenLoaded();
      case AppShortcut.resume:
        WidgetsBinding.instance
            .addPostFrameCallback((_) => widget.player.resume());
      case AppShortcut.search:
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _selectDestination(DockDestination.search);
        });
      case null:
        break;
    }
    // Opened from a collaboration link: join it once signed in.
    final collabToken = AppConfiguration.takeInitialCollabToken();
    if (collabToken != null && playlists != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        joinCollabPlaylist(context,
            collabToken: collabToken,
            controller: playlists,
            libraryTracks: _unifiedTracks(),
            player: widget.player);
      });
    }
    widget.uploads.addListener(_onUploadChanged);
  }

  /// «پخش تصادفی کتابخانه»: shuffles the library once it is loaded.
  Future<void> _shuffleWhenLoaded() async {
    if (widget.library.tracks.isEmpty) await widget.library.load();
    if (!mounted) return;
    final tracks = _unifiedTracks();
    await _playLibraryTracks(context, widget.player, tracks, shuffle: true);
  }

  @override
  void dispose() {
    widget.notifications?.stopPolling();
    if (widget.recentSearches == null) _recentSearches.dispose();
    _tabs.dispose();
    _lifecycle.dispose();
    widget.uploads.removeListener(_onUploadChanged);
    _syncFinished.cancel();
    widget.library.removeListener(_onLibraryChanged);
    widget.localAudio.removeListener(_onLocalAudioChanged);
    super.dispose();
  }

  void _onUploadChanged() {
    final phase = widget.uploads.phase;
    if (phase == UploadPhase.done && _lastPhase != UploadPhase.done) {
      widget.library.load();
    }
    _lastPhase = phase;
  }

  Future<void> _pickAndUpload() async {
    final uploads = widget.uploads;
    final files = await widget.picker.pickMany(onReading: uploads.readingFile);
    if (files == null) return uploads.pickCancelled();
    await uploads.uploadAll(files);
  }

  void _onSyncFinished(SyncOperation operation) {
    if (!mounted) return;
    final title = operation.track.title;
    final error = operation.error;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(switch ((operation.kind, error)) {
        (SyncKind.upload, null) => '«$title» روی سرور آپلود شد.',
        (SyncKind.download, null) => widget.sync.downloadsToDevice
            ? '«$title» روی دستگاه ذخیره شد و بدون اینترنت پخش می‌شود.'
            : 'دانلود «$title» در مرورگر شروع شد.',
        (final kind, final error?) =>
          '${_syncVerb(kind)} «$title» ناموفق بود. ${syncErrorMessage(error)}',
      }),
    ));
  }

  Future<void> _confirmRemoveFromDevice(Track track) async {
    final synced = locationOf(track) == TrackLocation.synced;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(RhythmoIcons.deviceMobile),
        title: Text('حذف «${track.title}» از دستگاه؟'),
        content: Text(synced
            ? 'فایل از حافظهٔ دستگاه پاک می‌شود و نسخهٔ سرور می‌ماند.'
            : 'این آهنگ روی سرور نیست؛ با حذف از دستگاه برای همیشه پاک می‌شود.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: synced
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف از دستگاه'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await widget.localAudio.delete(track);
    if (!mounted) return;
    final message = switch (result) {
      DeviceDeleteResult.deleted => '«${track.title}» از دستگاه حذف شد.',
      DeviceDeleteResult.declined => null,
      DeviceDeleteResult.permissionDenied =>
        'ریتمو اجازهٔ تغییر حافظهٔ دستگاه را ندارد.',
      DeviceDeleteResult.failed => 'حذف از دستگاه ناموفق بود.',
    };
    if (result == DeviceDeleteResult.deleted && !synced) {
      await widget.player.removeTrack(track.id);
    }
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Publishes [track] to the store, or makes it private again (#284).
  Future<void> _setPublished(Track track, bool published) async {
    final messenger = ScaffoldMessenger.of(context);
    final state = await widget.library.setPublished(track, published);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(switch (state) {
          null => 'تغییر انتشار ثبت نشد. دوباره تلاش کن.',
          PublishState.published =>
            '«${track.title}» در گنجینه منتشر شد. بدون نام تو نمایش داده می‌شود.',
          PublishState.pending =>
            'درخواست انتشار «${track.title}» برای مدیر فرستاده شد. بعد از تأیید در گنجینه می‌آید.',
          _ => published
              ? 'انتشار «${track.title}» ثبت نشد.'
              : '«${track.title}» دیگر منتشر نمی‌شود، مگر در یک فهرست پخش عمومی باشد.',
        }),
      ));
  }

  Future<void> _editTrackMetadata(Track track) async {
    Track? synced;
    if (!track.id.startsWith('device:') && track.isLocal) {
      await widget.localAudio.rememberCloudCopy(track, track.id);
      if (!mounted) return;
      if (OfflinePlaybackScope.maybeOf(context)?.offline ?? false) {
        final device = widget.localAudio.tracks
            .where((copy) => copy.sourceUri == track.sourceUri)
            .firstOrNull;
        if (device != null) {
          synced = track;
          track = device;
        }
      }
    }
    if (track.id.startsWith('device:')) {
      final original = await widget.localAudio.metadataForEditing(track);
      if (!mounted) return;
      if (original == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('خواندن اطلاعات فایل ناموفق بود؛ فایل تغییر نکرد.')));
        return;
      }
      track = original;
    }
    final saved = await showTrackMetadataEditor(
      context,
      track: track,
      suggestions: MetadataSuggestions.fromTracks(_unifiedTracks()),
      onSave: (draft, version) => track.id.startsWith('device:')
          ? widget.player.whileEditingLocalFile(
              track,
              () => widget.localAudio
                  .saveTrackMetadata(track, draft, version: version))
          : widget.library.saveTrackMetadata(track.id, draft, version: version),
      onChangeCover:
          track.id.startsWith('device:') || !widget.library.canSetCovers
              ? null
              : (image, version) async {
                  final result = await widget.library
                      .setTrackCover(track.id, image, version: version);
                  if (result case MetadataSaved(track: final updated)) {
                    widget.player.updateTrack(updated);
                    widget.playlists?.updateTrack(updated);
                  }
                  return result;
                },
      pickCover: pickCoverImage,
    );
    if (saved == null) return;
    if (synced case final cloud?) {
      widget.player.updateTrack(LibraryEntry(cloud: cloud, local: saved)
          .trackForDisplay(offline: true));
    } else {
      widget.player.updateTrack(saved);
      widget.playlists?.updateTrack(saved);
    }
    if (!mounted) return;
    final message = saved.id.startsWith('device:')
        ? 'اطلاعات در فایل «${saved.fileName}» ذخیره شد.'
        : switch (saved.embeddedTags.status) {
            EmbeddedTagStatus.pending =>
              'ذخیره شد؛ اطلاعات تا چند لحظهٔ دیگر در خود فایل هم نوشته می‌شود.',
            EmbeddedTagStatus.unsupported =>
              'ذخیره شد؛ این قالب فایل برچسب داخلی قابل ویرایش ندارد.',
            _ => 'اطلاعات «${saved.title}» ذخیره شد.',
          };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDeleteTrack(Track track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(RhythmoIcons.trash),
        title: Text('حذف «${track.title}»؟'),
        content: Text(locationOf(track) == TrackLocation.synced
            ? 'نسخهٔ سرور برای همیشه از فضای ابری و فهرست‌های پخش حذف می‌شود؛ '
                'فایل روی دستگاه می‌ماند.'
            : 'این آهنگ برای همیشه از فضای ابری و فهرست‌های پخش حذف می‌شود. '
                'این کار قابل بازگشت نیست.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(locationOf(track) == TrackLocation.synced
                ? 'حذف از سرور'
                : 'حذف برای همیشه'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final deleted = await widget.library.deleteTrack(track.id);
    if (!mounted) return;
    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حذف آهنگ ناموفق بود. دوباره تلاش کن.')),
      );
      return;
    }
    await widget.player.removeTrack(track.id);
    widget.recent?.remove(track.id);
    if (!mounted) return;
    widget.playlists?.load();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('«${track.title}» حذف شد.')),
    );
  }

  /// Deletes several selected songs from the server after one confirmation.
  Future<void> _confirmDeleteTracks(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    if (tracks.length == 1) return _confirmDeleteTrack(tracks.single);
    final count = persianDigits(tracks.length);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(RhythmoIcons.trash),
        title: Text('حذف $count آهنگ؟'),
        content: const Text(
            'نسخهٔ سرور این آهنگ‌ها برای همیشه از فضای ابری و فهرست‌های پخش '
            'حذف می‌شود؛ فایل‌هایی که روی دستگاه هم هستند، می‌مانند.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text('حذف $count آهنگ'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    var deleted = 0;
    for (final track in tracks) {
      if (!await widget.library.deleteTrack(track.id)) continue;
      deleted++;
      await widget.player.removeTrack(track.id);
      widget.recent?.remove(track.id);
    }
    if (!mounted) return;
    if (deleted > 0) widget.playlists?.load();
    final failed = tracks.length - deleted;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(failed == 0
          ? '$count آهنگ حذف شد.'
          : deleted == 0
              ? 'حذف آهنگ‌ها ناموفق بود. دوباره تلاش کن.'
              : '${persianDigits(deleted)} آهنگ حذف شد؛ '
                  'حذف ${persianDigits(failed)} آهنگ ناموفق بود.'),
    ));
  }

  /// Removes several selected songs from this device after one
  /// confirmation, stopping if the system asks and the listener declines.
  Future<void> _confirmRemoveTracksFromDevice(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    if (tracks.length == 1) return _confirmRemoveFromDevice(tracks.single);
    final count = persianDigits(tracks.length);
    final onlyHere = tracks
        .where((track) => locationOf(track) != TrackLocation.synced)
        .length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(RhythmoIcons.deviceMobile),
        title: Text('حذف $count آهنگ از دستگاه؟'),
        content: Text(onlyHere == 0
            ? 'فایل‌ها از حافظهٔ دستگاه پاک می‌شوند و نسخهٔ سرورشان می‌ماند.'
            : '${persianDigits(onlyHere)} آهنگ روی سرور نیست و با حذف از '
                'دستگاه برای همیشه پاک می‌شود.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: onlyHere == 0
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف از دستگاه'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    var removed = 0;
    String? problem;
    for (final track in tracks) {
      final result = await widget.localAudio.delete(track);
      if (result == DeviceDeleteResult.declined) break;
      if (result == DeviceDeleteResult.permissionDenied) {
        problem = 'ریتمو اجازهٔ تغییر حافظهٔ دستگاه را ندارد.';
        break;
      }
      if (result == DeviceDeleteResult.failed) {
        problem = 'حذف بعضی آهنگ‌ها از دستگاه ناموفق بود.';
        continue;
      }
      removed++;
      if (locationOf(track) != TrackLocation.synced) {
        await widget.player.removeTrack(track.id);
      }
    }
    if (!mounted) return;
    final message = [
      if (removed > 0) '${persianDigits(removed)} آهنگ از دستگاه حذف شد.',
      if (problem != null) problem,
    ].join(' ');
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Asks the bot to send several selected songs, with one summary.
  Future<void> _sendTracksToBot(List<Track> tracks, MessengerBot bot) async {
    if (tracks.isEmpty) return;
    if (tracks.length == 1) return _sendToBot(tracks.single, bot);
    final links = widget.botLinks;
    if (links == null) return;
    var queued = 0, tooLarge = 0, failed = 0;
    var notLinked = false;
    for (final track in tracks) {
      switch (await links.send(bot.provider, track.id)) {
        case BotSendResult.queued:
          queued++;
        case BotSendResult.tooLarge:
          tooLarge++;
        case BotSendResult.failed:
          failed++;
        case BotSendResult.notLinked:
          notLinked = true;
      }
      if (notLinked) break;
    }
    if (!mounted) return;
    final message = notLinked
        ? 'گفتگوی ${bot.name} دیگر به حسابت وصل نیست. از تنظیمات دوباره وصلش کن.'
        : [
            if (queued > 0)
              'بات ریتمو ${persianDigits(queued)} آهنگ را در ${bot.name} برایت می‌فرستد.',
            if (tooLarge > 0)
              '${persianDigits(tooLarge)} آهنگ برای فرستادن بزرگ است.',
            if (failed > 0) 'فرستادن ${persianDigits(failed)} آهنگ ناموفق بود.',
          ].join(' ');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _managePlaylists() {
    final playlists = widget.playlists;
    if (playlists == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
              appBar: AppBar(
                title: const Text('فهرست‌های پخش'),
              ),
              bottomNavigationBar: MiniPlayer(player: widget.player),
              body: RhythmoBackdrop(
                  child: PlaylistsView(
                      controller: playlists,
                      libraryTracks: _unifiedTracks(),
                      player: widget.player,
                      onSharedSaved: widget.library.load,
                      onImportFromDevice: _importFromDeviceAction)),
            )));
  }

  Future<void> _openPopular() async {
    final playlists = widget.playlists;
    if (playlists == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PopularPlaylistsScreen(
        controller: playlists,
        player: widget.player,
        onSaved: widget.library.load,
      ),
    ));
    if (mounted) playlists.load();
  }

  Future<void> _openChannel(String shareToken) async {
    final playlists = widget.playlists;
    if (playlists == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SharedPlaylistScreen(
        shareToken: shareToken,
        controller: playlists,
        player: widget.player,
        onSaved: widget.library.load,
      ),
    ));
    if (mounted) widget.notifications?.load();
  }

  Future<void> _openNotifications() async {
    final notifications = widget.notifications;
    final playlists = widget.playlists;
    if (notifications == null || playlists == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NotificationsScreen(
        controller: notifications,
        playlists: playlists,
        player: widget.player,
        onSaved: widget.library.load,
      ),
    ));
    if (mounted) notifications.refreshUnread();
  }

  void _openStore() {
    final store = widget.store;
    if (store == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => StoreScreen(controller: store, player: widget.player),
    ));
  }

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(
            email: widget.email,
            displayName: widget.displayName,
            onSetDisplayName: widget.onSetDisplayName,
            verified: widget.verified,
            onLogout: widget.onLogout,
            onFeedback: widget.onFeedback,
            onDeleteAccount: widget.onDeleteAccount,
            onSignOutEverywhere: widget.onSignOutEverywhere,
            cache: widget.cache,
            botLinks: widget.botLinks,
            storageRequests: widget.storageRequests,
            library: widget.library,
            player: widget.player,
            onManagePlaylists:
                widget.playlists == null ? null : _managePlaylists,
          ),
        ))
        // A chat may have been linked meanwhile; offer sending to it.
        .then((_) => widget.botLinks?.load());
  }

  Future<void> _sendToBot(Track track, MessengerBot bot) async {
    final links = widget.botLinks;
    if (links == null) return;
    final result = await links.send(bot.provider, track.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(switch (result) {
        BotSendResult.queued =>
          'بات ریتمو «${track.title}» را در ${bot.name} برایت می‌فرستد.',
        BotSendResult.notLinked =>
          'گفتگوی ${bot.name} دیگر به حسابت وصل نیست. از تنظیمات دوباره وصلش کن.',
        BotSendResult.tooLarge =>
          '«${track.title}» برای فرستادن با بات ${bot.name} بزرگ است.',
        BotSendResult.failed =>
          'فرستادن به ${bot.name} ناموفق بود. دوباره تلاش کن.',
      }),
    ));
  }

  Future<void> _refreshLibrary() async {
    widget.botLinks?.load();
    widget.recent?.load();
    widget.forYou?.load();
    if (widget.localAudio.supported) widget.localAudio.load();
    final ok = await widget.library.load();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('به‌روزرسانی فهرست ناموفق بود.')),
      );
    }
  }

  /// Each file once: the account's tracks, matched with their copies on
  /// this device, then the device's other music.
  VoidCallback? get _importFromDeviceAction =>
      _devicePlaylists?.supported ?? false ? _importDevicePlaylists : null;

  List<Track> _unifiedTracks() => [
        for (final entry in mergeLibrary(
            widget.library.tracks, widget.localAudio.tracks,
            deviceLinks: widget.localAudio.deviceLinks))
          entry.trackForDisplay(
              offline: OfflinePlaybackScope.maybeOf(context)?.offline ?? false),
      ];

  /// Search is a global header action; the dock keeps only primary places.
  List<Widget> _headerActions(BuildContext context) => [
        IconButton(
          onPressed: () => _selectDestination(DockDestination.search),
          tooltip: 'جست‌وجو',
          icon: const Icon(RhythmoIcons.magnifyingGlass),
        ),
        if (widget.notifications != null && widget.playlists != null)
          NotificationsButton(
              controller: widget.notifications!, onOpen: _openNotifications),
        if (widget.onAdmin case final openAdmin?)
          IconButton(
            onPressed: openAdmin,
            tooltip: 'مدیریت ریتمو',
            icon: const Icon(RhythmoIcons.shieldCheck),
          ),
        // The account and settings open from here; the dock is for music.
        IconButton(
          onPressed: _openSettings,
          tooltip: 'حساب',
          icon: AccountAvatar(verified: widget.verified, size: 28),
        ),
        SizedBox(
            width: MediaQuery.sizeOf(context).width >= 720
                ? RhythmoSpace.xxl
                : RhythmoSpace.sm),
      ];

  /// Brand and actions share one toolbar above the category tabs.
  Widget _header(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final tabs = TabBar(
      controller: _tabs,
      // On a phone the four short tabs share the width so all stay in view;
      // on wide screens they sit together at the start.
      isScrollable: wide || _visibleTabs.length > 4,
      tabAlignment: wide || _visibleTabs.length > 4
          ? TabAlignment.start
          : TabAlignment.fill,
      labelStyle: Theme.of(context).textTheme.titleSmall,
      unselectedLabelStyle: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.w400),
      // Phone tabs share a narrow width: tighter padding, and a label that
      // still does not fit shrinks a little instead of being clipped.
      labelPadding: wide
          ? const EdgeInsets.symmetric(horizontal: RhythmoSpace.lg)
          : const EdgeInsets.symmetric(horizontal: RhythmoSpace.xs),
      // Compact: the pill sits inside the page gutter and is shorter than
      // the 48 px row it lives in, which stays the touch target.
      padding: EdgeInsets.symmetric(
          horizontal: wide ? RhythmoSpace.xxl : RhythmoSpace.lg),
      indicatorPadding: const EdgeInsets.symmetric(vertical: RhythmoSpace.sm),
      dividerHeight: 0,
      // Keeps the focus tint rounded like the pill.
      splashBorderRadius: BorderRadius.circular(RhythmoRadii.pill),
      tabs: [for (final tab in _visibleTabs) _TabLabel(tab.label)],
    );
    return SliverOverlapAbsorber(
      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
      sliver: _appBar(context, bottom: tabs),
    );
  }

  /// The brand and actions, over every dock destination; the library adds
  /// its category tabs as [bottom].
  Widget _appBar(BuildContext context, {PreferredSizeWidget? bottom}) {
    final wide = MediaQuery.sizeOf(context).width >= 720;
    return wide
        ? SliverAppBar(
            pinned: true,
            toolbarHeight: 76,
            titleSpacing: 32,
            title: const RhythmoBrand(compact: false),
            actions: _headerActions(context),
            bottom: bottom,
          )
        : SliverAppBar(
            pinned: true,
            titleSpacing: 16,
            title: const RhythmoBrand(compact: true),
            // Opaque, because the lists scroll underneath it.
            backgroundColor: Theme.of(context).colorScheme.surface,
            actions: _headerActions(context),
            bottom: bottom,
          );
  }

  void _selectDestination(DockDestination destination) =>
      setState(() => _destination = destination);

  Widget _destinationBody(BuildContext context) => switch (_destination) {
        DockDestination.search => _searchDestination(),
        DockDestination.home => HomeView(
            header: _appBar(context),
            player: widget.player,
            changes: _libraryChanges,
            tracks: _unifiedTracks,
            recent: widget.recent,
            forYou: widget.forYou,
            notifications:
                widget.playlists == null ? null : widget.notifications,
            onOpenNotifications: _openNotifications,
            onOpenChannel: _openChannel,
            onAddMusic: _showAddMenu,
            onOpenLibrary: () => _selectDestination(DockDestination.library),
            onPopular: widget.playlists == null ? null : _openPopular,
            onStore: widget.store == null ? null : _openStore,
            onIdentify: widget.identify == null
                ? null
                : () => openIdentify(context, widget.identify!, widget.player),
            onFriends: switch (SocialScope.maybeOf(context)) {
              final social? => () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => FriendsFeedScreen(social: social))),
              null => null,
            },
          ),
        // The list's SliverOverlapInjector reads this absorber. Without it
        // the handle kept the library's taller header (with its tabs) and
        // pushed a short list down the page.
        DockDestination.liked => NestedScrollView(
            headerSliverBuilder: (context, _) => [
              SliverOverlapAbsorber(
                handle:
                    NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                sliver: _appBar(context),
              ),
            ],
            body: _favoritesBody(),
          ),
        _ => NestedScrollView(
            headerSliverBuilder: (context, _) => [_header(context)],
            body: TabBarView(
              controller: _tabs,
              physics: libraryTabViewPhysics(),
              children: [
                for (final tab in _visibleTabs)
                  _Tab(key: ValueKey(tab), child: _tabBody(tab))
              ],
            ),
          ),
      };

  Widget _favoritesBody() => ListenableBuilder(
      listenable: Listenable.merge([_libraryChanges, widget.player.favorites]),
      builder: (context, _) {
        final tracks = widget.player.favorites.likedFrom(_unifiedTracks());
        return tracks.isEmpty
            ? const RhythmoStateView(
                icon: RhythmoIcons.heart,
                title: 'هنوز آهنگی را پسند نکرده‌ای',
                message: 'با قلب کنار هر آهنگ، اینجا جمعش کن.',
              )
            : _trackList(tracks);
      });

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
        // Navigating back from a dock destination returns to the library.
        canPop: _destination == DockDestination.library,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && mounted) {
            _selectDestination(DockDestination.library);
          }
        },
        child: _buildScaffold(context),
      );

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: RhythmoDock(
        player: widget.player,
        selected: _destination,
        onSelect: _selectDestination,
      ),
      floatingActionButtonLocation: const _LibraryAddButtonLocation(),
      floatingActionButton: _destination != DockDestination.library ||
              _visibleTabs[_tabs.index] != LibraryTab.tracks
          ? null
          : FloatingActionButton(
              heroTag: 'add-music',
              tooltip: 'افزودن موسیقی',
              onPressed: _showAddMenu,
              child: const Icon(RhythmoIcons.plus),
            ),
      body: RhythmoBackdrop(child: _destinationBody(context)),
    );
  }

  Widget _tabBody(LibraryTab tab) => switch (tab) {
        LibraryTab.tracks => _unifiedLibrary(),
        LibraryTab.playlists => PlaylistsView(
            controller: widget.playlists!,
            libraryTracks: _unifiedTracks(),
            player: widget.player,
            onSharedSaved: widget.library.load,
            onImportFromDevice: _importFromDeviceAction,
            underHeader: true),
        LibraryTab.newOnDevice => _newOnDeviceTab(),
        LibraryTab.albums => _groupsTab(albums: true),
        LibraryTab.artists => _groupsTab(albums: false),
      };

  /// The device's music added in the last 30 days, newest first, with the
  /// library's row actions.
  Widget _newOnDeviceTab() => ListenableBuilder(
        listenable: _libraryChanges,
        builder: (context, _) {
          final tracks = recentlyAddedToDevice(
            mergeLibrary(widget.library.tracks, widget.localAudio.tracks,
                deviceLinks: widget.localAudio.deviceLinks),
            now: DateTime.now(),
            offline: OfflinePlaybackScope.maybeOf(context)?.offline ?? false,
          );
          if (tracks.isNotEmpty) {
            return RefreshIndicator(
              onRefresh: _refreshLibrary,
              child: _trackList(tracks, filterable: false),
            );
          }
          final status = widget.localAudio.status;
          final notice = _DeviceNotice.fromStatus(status, true);
          return RefreshIndicator(
            onRefresh: _refreshLibrary,
            child: _TabScrollView(slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 56),
                  child: status == LocalAudioViewStatus.loading ||
                          status == LocalAudioViewStatus.idle
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          children: [
                            if (notice != null) ...[
                              _DeviceStatusBanner(notice: notice),
                              const SizedBox(height: 16),
                            ],
                            const _LibraryState(
                              icon: RhythmoIcons.deviceMobile,
                              title: 'آهنگ تازه‌ای روی دستگاه نیست',
                              message:
                                  'آهنگ‌هایی که در ۳۰ روز گذشته به حافظهٔ دستگاه اضافه شده‌اند، جدیدترین اول، این‌جا می‌آیند.',
                            ),
                          ],
                        ),
                ),
              ),
            ]),
          );
        },
      );

  Widget _groupsTab({required bool albums}) => ListenableBuilder(
        listenable: Listenable.merge([widget.library, widget.localAudio]),
        builder: (context, _) {
          final tracks = _unifiedTracks();
          return _GroupList(
            groups: albums ? groupByAlbum(tracks) : groupByArtist(tracks),
            albums: albums,
            onOpen: (group) => _openGroup(group, albums: albums),
          );
        },
      );

  void _openGroup(TrackGroup group, {required bool albums}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _TrackGroupScreen(
        groupKey: group.key,
        albums: albums,
        library: Listenable.merge([widget.library, widget.localAudio]),
        tracks: _unifiedTracks,
        player: widget.player,
      ),
    ));
  }

  /// [tracks] with the library's row actions: playlists, bots, sync,
  /// editing and deleting.
  _TrackList _trackList(
    List<Track> tracks, {
    Widget? top,
    _DeviceNotice? deviceNotice,
    bool filterable = true,
    bool nested = true,
    bool collapseLectures = false,
    bool asSliver = false,
    VoidCallback? onPlay,
  }) =>
      _TrackList(
        collapseLectures: collapseLectures,
        asSliver: asSliver,
        onPlay: onPlay,
        top: top,
        tracks: tracks,
        player: widget.player,
        playlists: widget.playlists,
        onDelete: _confirmDeleteTrack,
        onEditMetadata: _editTrackMetadata,
        onSetPublished: widget.library.canPublish ? _setPublished : null,
        isDeleting: (trackId) =>
            widget.library.isDeleting(trackId) ||
            widget.library.isUpdating(trackId),
        linkedBots: widget.botLinks?.linkedBots ?? const [],
        onSendToBot: _sendToBot,
        onDeleteMany: _confirmDeleteTracks,
        onSendManyToBot: _sendTracksToBot,
        sync: widget.sync,
        onRemoveFromDevice:
            widget.localAudio.supported ? _confirmRemoveFromDevice : null,
        onRemoveManyFromDevice:
            widget.localAudio.supported ? _confirmRemoveTracksFromDevice : null,
        deviceNotice: deviceNotice,
        filterable: filterable,
        nested: nested,
      );

  Listenable get _libraryChanges => Listenable.merge([
        widget.library,
        widget.localAudio,
        widget.sync,
        if (widget.botLinks != null) widget.botLinks,
      ]);

  Widget _searchDestination() => LibrarySearchScreen(
        embedded: true,
        onBack: () => _selectDestination(DockDestination.library),
        changes: _libraryChanges,
        tracks: _unifiedTracks,
        libraryTracks: _unifiedTracks,
        sync: widget.sync,
        onOpenLibrary: () {
          _tabs.index = _visibleTabs.indexOf(LibraryTab.tracks);
          _selectDestination(DockDestination.library);
        },
        libraryRows: (tracks, onPlay) => _trackList(tracks,
            asSliver: true, filterable: false, onPlay: onPlay),
        playlists: widget.playlists,
        player: widget.player,
        onSharedSaved: widget.library.load,
        recentSearches: _recentSearches,
        store: widget.store,
        onOpenStore: widget.store == null ? null : _openStore,
      );

  Widget _unifiedLibrary() => ListenableBuilder(
        listenable: _libraryChanges,
        builder: (context, _) {
          final localStatus = widget.localAudio.status;
          final localLoading = widget.localAudio.supported &&
              (localStatus == LocalAudioViewStatus.idle ||
                  localStatus == LocalAudioViewStatus.loading);
          final tracks = _unifiedTracks();
          final top = Column(
            children: [
              if (widget.onVerifyEmail case final verify?)
                EmailVerificationBanner(onOpen: verify),
              if (widget.player.journey case final journey?)
                JourneyCard(
                  journey: journey,
                  tracks: tracks,
                  player: widget.player,
                ),
              UploadStatusCard(controller: widget.uploads),
              if (widget.linkImports case final links?)
                LinkImportFailures(controller: links),
              if (widget.library.importsInProgress case final n when n > 0)
                _ImportsInProgress(count: n),
            ],
          );
          Widget state(Widget child) => _TabScrollView(slivers: [
                SliverToBoxAdapter(child: top),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 56),
                    child: child,
                  ),
                ),
              ]);

          if (tracks.isEmpty &&
              (widget.library.status == LibraryStatus.loading ||
                  localLoading)) {
            return state(const Center(child: CircularProgressIndicator()));
          }
          if (widget.library.status == LibraryStatus.error && tracks.isEmpty) {
            return state(_LoadError(onRetry: widget.library.load));
          }
          final notice = _DeviceNotice.fromStatus(
            localStatus,
            widget.localAudio.supported,
          );
          return RefreshIndicator(
            onRefresh: _refreshLibrary,
            child: tracks.isEmpty
                ? state(_EmptyLibrary(
                    deviceNotice: notice,
                    showsDeviceMusic: widget.localAudio.supported,
                    onUpload: _pickAndUpload,
                  ))
                : _trackList(tracks,
                    top: top, deviceNotice: notice, collapseLectures: true),
          );
        },
      );
}

/// «آپلود» or «دانلود», for a transfer's labels.
String _syncVerb(SyncKind kind) => switch (kind) {
      SyncKind.upload => 'آپلود',
      SyncKind.download => 'دانلود',
    };

enum _TrackAction {
  playNext,
  addToQueue,
  addToPlaylist,
  keepOffline,
  sendToBot,
  shareAudio,
  uploadToServer,
  downloadToDevice,
  removeFromDevice,
  retrySync,
  cancelSync,
  dismissSync,
  editMetadata,
  like,
  publish,
  delete,
}

/// One library tab, kept alive so its scroll position survives switching
/// tabs.
class _Tab extends StatefulWidget {
  const _Tab({super.key, required this.child});

  final Widget child;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Albums or artists, each played from its first track when tapped.
/// Albums as a grid of cards, or artists as a list; each opens its page.
class _GroupList extends StatelessWidget {
  const _GroupList({
    required this.groups,
    required this.albums,
    required this.onOpen,
  });

  final List<TrackGroup> groups;
  final bool albums;
  final void Function(TrackGroup group) onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (groups.isEmpty) {
      return _TabScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 56, 8, 0),
            sliver: SliverToBoxAdapter(
              child: _LibraryState(
                icon: albums ? RhythmoIcons.vinylRecord : RhythmoIcons.user,
                title: albums ? 'هنوز آلبومی نیست' : 'هنوز خواننده‌ای نیست',
                message: 'با افزودن موسیقی، آلبوم‌ها و خواننده‌ها اینجا '
                    'دسته‌بندی می‌شوند.',
              ),
            ),
          ),
        ],
      );
    }
    if (albums) {
      return _TabScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.only(top: 8),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisSpacing: 16,
                crossAxisSpacing: 14,
                // The square cover plus two lines of text.
                childAspectRatio: 0.74,
              ),
              itemCount: groups.length,
              itemBuilder: (context, index) => _AlbumCard(
                group: groups[index],
                onTap: () => onOpen(groups[index]),
              ),
            ),
          ),
        ],
      );
    }
    return _TabScrollView(
      slivers: [
        SliverList.builder(
          itemCount: groups.length,
          itemBuilder: (context, index) {
            final group = groups[index];
            return ListTile(
              minTileHeight: 64,
              minVerticalPadding: 6,
              contentPadding:
                  const EdgeInsetsDirectional.only(start: 8, end: 8),
              leading: _GroupArt(albums: false, size: 48),
              title: Text(
                group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: group.unknown ? colors.onSurfaceVariant : null,
                ),
              ),
              subtitle: Text(
                '${persianDigits(group.tracks.length)} آهنگ',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              trailing: const Icon(RhythmoIcons.caretLeft),
              onTap: () => onOpen(group),
            );
          },
        ),
      ],
    );
  }
}

/// A rounded square for an album, a circle for an artist.
class _GroupArt extends StatelessWidget {
  const _GroupArt({required this.albums, required this.size});

  final bool albums;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(albums ? size * 0.16 : size / 2),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [colors.surfaceContainerHighest, colors.primaryContainer],
        ),
      ),
      child: Icon(
        albums ? RhythmoIcons.vinylRecord : RhythmoIcons.user,
        size: size * 0.45,
        color: colors.onSurfaceVariant,
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.group, required this.onTap});

  final TrackGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(RhythmoRadii.lg),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _GroupArt(albums: true, size: constraints.maxWidth),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            group.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w500,
              color: group.unknown ? colors.onSurfaceVariant : null,
            ),
          ),
          Text(
            [
              if (group.artist case final artist?) artist,
              '${persianDigits(group.tracks.length)} آهنگ'
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// One album or artist: its tracks, with play-all and shuffle. It follows
/// the library, so edits and deletions show up while it is open.
class _TrackGroupScreen extends StatelessWidget {
  const _TrackGroupScreen({
    required this.groupKey,
    required this.albums,
    required this.library,
    required this.tracks,
    required this.player,
  });

  final String groupKey;
  final bool albums;
  final Listenable library;
  final List<Track> Function() tracks;
  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([library, player.currentTrackChanges]),
      builder: (context, _) {
        final all = tracks();
        final group = groupWithKey(
            albums ? groupByAlbum(all) : groupByArtist(all), groupKey);
        final theme = Theme.of(context);
        return Scaffold(
          appBar: AppBar(
            title: Text(
              group?.name ?? (albums ? 'آلبوم' : 'خواننده'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          bottomNavigationBar: MiniPlayer(player: player),
          body: RhythmoBackdrop(
            child: group == null
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: _LibraryState(
                      icon: RhythmoIcons.musicNotesMinus,
                      title: 'آهنگی نمانده است',
                      message: 'آهنگ‌های این بخش حذف یا ویرایش شده‌اند.',
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.maxWidth >= 900
                          ? (constraints.maxWidth - 880) / 2
                          : 16.0;
                      final groupTracks = group.tracks;
                      return CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(side, 20, side, 8),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                children: [
                                  _GroupArt(albums: albums, size: 132),
                                  const SizedBox(height: 16),
                                  Text(
                                    group.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (group.artist case final artist?)
                                        artist,
                                      '${persianDigits(groupTracks.length)} آهنگ',
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      FilledButton.icon(
                                        style: rhythmoPlayStyle(context),
                                        onPressed: () => _playLibraryTracks(
                                            context, player, groupTracks),
                                        icon: const Icon(RhythmoIcons.playFill),
                                        label: const Text('پخش همه'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => _playLibraryTracks(
                                            context, player, groupTracks,
                                            shuffle: true),
                                        icon: const Icon(RhythmoIcons.shuffle),
                                        label: const Text('پخش تصادفی'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            // Room for the mini player under the last row.
                            padding: EdgeInsets.fromLTRB(side, 8, side, 128),
                            sliver: SliverList.builder(
                              itemCount: groupTracks.length,
                              itemBuilder: (context, index) {
                                final track = groupTracks[index];
                                return _TrackRow(
                                  track: track,
                                  current: player.track?.id == track.id,
                                  onTap: () =>
                                      player.playTapped(groupTracks, index),
                                  actions: null,
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _TrackList extends StatefulWidget {
  const _TrackList({
    this.top,
    required this.tracks,
    required this.player,
    this.playlists,
    this.onDelete,
    this.onEditMetadata,
    this.onSetPublished,
    this.isDeleting,
    this.linkedBots = const [],
    this.onSendToBot,
    this.sync,
    this.onRemoveFromDevice,
    this.onDeleteMany,
    this.onRemoveManyFromDevice,
    this.onSendManyToBot,
    this.deviceNotice,
    this.filterable = true,
    this.nested = true,
    this.collapseLectures = false,
    this.asSliver = false,
    this.onPlay,
  });

  /// Shown above the search, scrolling with the list.
  final Widget? top;
  final List<Track> tracks;
  final PlayerController player;
  final PlaylistsController? playlists;
  final Future<void> Function(Track track)? onDelete;
  final Future<void> Function(Track track)? onEditMetadata;

  /// Publishes the track to the store or makes it private (#284).
  final Future<void> Function(Track track, bool published)? onSetPublished;
  final bool Function(String trackId)? isDeleting;

  /// Bots with a linked chat, offered as «ارسال به …» for each track.
  final List<MessengerBot> linkedBots;
  final Future<void> Function(Track track, MessengerBot bot)? onSendToBot;

  /// Device and server copies: when set, rows show transfers and offer
  /// uploading, retrying and cancelling.
  final LibrarySyncController? sync;
  final Future<void> Function(Track track)? onRemoveFromDevice;

  /// The same actions for several selected songs at once, each with one
  /// confirmation and one summary.
  final Future<void> Function(List<Track> tracks)? onDeleteMany;
  final Future<void> Function(List<Track> tracks)? onRemoveManyFromDevice;
  final Future<void> Function(List<Track> tracks, MessengerBot bot)?
      onSendManyToBot;
  final _DeviceNotice? deviceNotice;

  /// Whether the list can be searched and sorted; otherwise it keeps its
  /// order, as the recently played list does, with play-all on top.
  final bool filterable;

  /// Whether it is a tab under the library's collapsing header.
  final bool nested;

  /// Whether archive lectures fold into their own section, by topic,
  /// instead of mixing with the songs.
  final bool collapseLectures;
  final bool asSliver;
  final VoidCallback? onPlay;

  @override
  State<_TrackList> createState() => _TrackListState();
}

class _TrackListState extends State<_TrackList> {
  final Set<String> _selectedIds = {};

  @override
  void didUpdateWidget(covariant _TrackList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selectedIds.retainAll(widget.tracks.map((track) => track.id));
  }

  void _toggleSelection(Track track) => setState(() {
        if (!_selectedIds.remove(track.id)) _selectedIds.add(track.id);
      });

  /// Pinned above the rows while songs are selected, so its actions stay in
  /// reach however far the list scrolls.
  Widget _selectionBar(List<Track> visible) {
    final selected = widget.tracks
        .where((track) => _selectedIds.contains(track.id))
        .toList();
    final allVisible = visible.isNotEmpty &&
        visible.every((track) => _selectedIds.contains(track.id));
    final theme = Theme.of(context);
    final single =
        selected.length == 1 ? _actionsFor(context, selected.single) : null;
    return Material(
      color: theme.colorScheme.surface,
      child: SizedBox(
        height: _SelectionBarDelegate.height,
        child: Row(
          children: [
            IconButton(
              tooltip: 'لغو انتخاب',
              onPressed: () => setState(_selectedIds.clear),
              icon: const Icon(RhythmoIcons.x),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${persianDigits(selected.length)} آهنگ انتخاب‌شده',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton(
              tooltip: allVisible ? 'لغو انتخاب همه' : 'انتخاب همه',
              onPressed: visible.isEmpty
                  ? null
                  : () => setState(() {
                        final ids = visible.map((track) => track.id);
                        if (allVisible) {
                          _selectedIds.removeAll(ids);
                        } else {
                          _selectedIds.addAll(ids);
                        }
                      }),
              icon: Icon(allVisible
                  ? RhythmoIcons.checkCircleFill
                  : RhythmoIcons.checkCircle),
            ),
            IconButton(
              tooltip: 'پخش انتخاب‌شده‌ها',
              onPressed: selected.isEmpty
                  ? null
                  : () => _playLibraryTracks(context, widget.player, selected,
                      onReady: () => setState(_selectedIds.clear)),
              icon: const Icon(RhythmoIcons.playFill),
            ),
            if (single != null)
              single
            else if (selected.length > 1)
              _bulkActions(context, selected),
          ],
        ),
      ),
    );
  }

  bool _sharingAudio = false;

  Future<void> _shareAudio(List<Track> tracks) async {
    if (_sharingAudio || widget.sync == null) return;
    _sharingAudio = true;
    final messenger = ScaffoldMessenger.of(context);
    final progress = messenger.showSnackBar(const SnackBar(
      content: Text('در حال آماده‌سازی فایل برای اشتراک‌گذاری…'),
      duration: Duration(minutes: 5),
    ));
    var failed = false;
    try {
      await widget.sync!.shareAudio(tracks);
    } catch (_) {
      failed = true;
    } finally {
      _sharingAudio = false;
      progress.close();
    }
    if (failed && mounted) {
      messenger.showSnackBar(const SnackBar(
        content: Text('اشتراک‌گذاری فایل ممکن نشد. دوباره امتحان کنید.'),
      ));
    }
  }

  /// «اقدامات انتخاب‌شده‌ها»: what the row menu offers, for several songs.
  /// Listening actions apply to every song; managing ones only to the
  /// listener's own songs, as on each row.
  Widget _bulkActions(BuildContext context, List<Track> selected) {
    final own = [
      for (final track in selected)
        if (track.addedBy == null &&
            !track.fromStore &&
            widget.isDeleting?.call(track.id) != true)
          track
    ];
    final sync = widget.sync;
    bool idle(Track track) => sync?.operationFor(track.id) == null;
    final toUpload = sync == null
        ? const <Track>[]
        : [
            for (final track in own)
              if (idle(track) && locationOf(track) == TrackLocation.device)
                track
          ];
    final toDownload = sync == null
        ? const <Track>[]
        : [
            for (final track in own)
              if (idle(track) && locationOf(track) == TrackLocation.server)
                track
          ];
    final onServer = [
      for (final track in own)
        if (locationOf(track) != TrackLocation.device) track
    ];
    final onDevice = [
      for (final track in own)
        if (locationOf(track) != TrackLocation.server && idle(track)) track
    ];
    final queueable = [
      for (final track in selected)
        if (widget.player.track?.id != track.id) track
    ];
    final allLiked =
        selected.every((track) => widget.player.favorites.contains(track.id));
    final error = Theme.of(context).colorScheme.error;

    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback action, {
      bool destructive = false,
    }) =>
        PopupMenuItem(
          value: action,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: destructive ? error : null),
            title: Text(
              label,
              style: destructive ? TextStyle(color: error) : null,
            ),
          ),
        );
    String count(List<Track> tracks) => tracks.length == selected.length
        ? ''
        : ' (${persianDigits(tracks.length)})';
    void done() => setState(_selectedIds.clear);

    final items = <PopupMenuEntry<VoidCallback>>[
      if (queueable.isNotEmpty) ...[
        item(RhythmoIcons.queue, 'پخش بعدی', () {
          _enqueueAll(context, queueable, next: true);
          done();
        }),
        item(RhythmoIcons.listPlus, 'افزودن به صف', () {
          _enqueueAll(context, queueable, next: false);
          done();
        }),
      ],
      item(
        allLiked ? RhythmoIcons.heartFill : RhythmoIcons.heart,
        allLiked ? 'نپسندیدن همه' : 'پسندیدن همه',
        () {
          _likeAll(context, selected, like: !allLiked);
          done();
        },
      ),
      if (widget.playlists case final playlists?)
        item(RhythmoIcons.playlist, 'افزودن به فهرست پخش', () {
          addTracksToPlaylist(context, playlists, selected);
          done();
        }),
      if (toUpload.isNotEmpty)
        item(RhythmoIcons.cloudArrowUp, 'آپلود به سرور${count(toUpload)}', () {
          for (final track in toUpload) {
            sync!.upload(track);
          }
          done();
        }),
      if (toDownload.isNotEmpty)
        item(
          RhythmoIcons.cloudArrowDown,
          '${sync!.downloadsToDevice ? 'دانلود روی دستگاه' : 'دانلود فایل'}'
          '${count(toDownload)}',
          () {
            for (final track in toDownload) {
              sync.download(track);
            }
            done();
          },
        ),
      if (widget.sync?.canShareAudio == true &&
          own.length == selected.length &&
          own.every(
              (track) => track.sharedVia == null && track.viaPlaylist == null))
        item(RhythmoIcons.shareNetwork, 'اشتراک‌گذاری فایل صوتی', () {
          _shareAudio(selected);
        }),
      if (onServer.isNotEmpty && widget.onSendManyToBot != null)
        for (final bot in widget.linkedBots)
          item(RhythmoIcons.paperPlaneTilt,
              'ارسال به ${bot.name}${count(onServer)}', () {
            widget.onSendManyToBot!(onServer, bot);
            done();
          }),
      if (onDevice.isNotEmpty && widget.onRemoveManyFromDevice != null)
        item(RhythmoIcons.deviceMobile, 'حذف از دستگاه${count(onDevice)}', () {
          widget.onRemoveManyFromDevice!(onDevice);
          done();
        },
            destructive: onDevice
                .any((track) => locationOf(track) == TrackLocation.device)),
      if (onServer.isNotEmpty && widget.onDeleteMany != null)
        item(RhythmoIcons.trash, 'حذف آهنگ‌ها${count(onServer)}', () {
          widget.onDeleteMany!(onServer);
          done();
        }, destructive: true),
    ];
    return PopupMenuButton<VoidCallback>(
      tooltip: 'اقدامات انتخاب‌شده‌ها',
      icon: const Icon(RhythmoIcons.dotsThreeVertical),
      onSelected: (action) => action(),
      itemBuilder: (context) => items,
    );
  }

  Future<void> _enqueueAll(BuildContext context, List<Track> tracks,
      {required bool next}) async {
    final messenger = ScaffoldMessenger.of(context);
    final playing = widget.player.track != null;
    if (!playing) {
      await _playLibraryTracks(context, widget.player, tracks);
      return;
    }
    // «پخش بعدی» puts each one right after the current song, so going
    // backwards keeps the selection's order.
    for (final track in next ? tracks.reversed : tracks) {
      await widget.player.enqueue(track, next: next);
    }
    final count = persianDigits(tracks.length);
    messenger.showSnackBar(SnackBar(
        content: Text(next
            ? '$count آهنگ بعد از این آهنگ پخش می‌شود.'
            : '$count آهنگ به آخر صف رفت.')));
  }

  Future<void> _likeAll(BuildContext context, List<Track> tracks,
      {required bool like}) async {
    final messenger = ScaffoldMessenger.of(context);
    final favorites = widget.player.favorites;
    var failed = 0;
    var needsAccount = false;
    for (final track in tracks) {
      if (favorites.contains(track.id) == like) continue;
      switch (await favorites.toggleTrack(track)) {
        case TrackLikeResult.failed:
          failed++;
        case TrackLikeResult.needsAccount:
          needsAccount = true;
        case TrackLikeResult.done:
          break;
      }
    }
    if (failed == 0 && !needsAccount) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(failed > 0
              ? 'پسندیدن ${persianDigits(failed)} آهنگ ثبت نشد. دوباره تلاش کن.'
              : 'برای پسندیدن آهنگ‌های گنجینه وارد حسابت شو.')));
  }

  /// Kept for the whole session, whichever screen shows the list, and in
  /// the preferences for the next launch (#406).
  static TrackSort? _sessionSort;
  TrackSort _sort = _sessionSort ?? TrackSort.recent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sessionSort == null) {
      final saved = AppPreferencesScope.maybeOf(context)?.value.trackSort;
      if (saved != null && saved != _sort) _sort = saved;
    }
  }

  /// Searching happens on its own screen, from the header's search button.
  List<Track> get _sortedTracks =>
      widget.filterable ? sortTracks(widget.tracks, _sort) : widget.tracks;

  void _setSort(TrackSort sort) {
    setState(() {
      _sort = sort;
      _sessionSort = sort;
    });
    AppPreferencesScope.maybeOf(context)?.update(trackSort: sort);
  }

  /// The track's «اقدامات آهنگ» menu, or null when there is nothing to offer.
  Widget? _actionsFor(BuildContext context, Track track) {
    // Someone else's track, from a collaborative playlist, is theirs to
    // manage.
    // A store song is nobody's to manage here either.
    if (track.addedBy != null || track.fromStore) return null;
    final sync = widget.sync;
    final location = locationOf(track);
    final onServer = location != TrackLocation.device;
    final onDevice = location != TrackLocation.server;
    final operation = sync?.operationFor(track.id);
    // Browsers keep only the songs the listener chose for offline play.
    final offline = OfflineSongsScope.maybeOf(context);
    if (widget.isDeleting?.call(track.id) == true) {
      return const SizedBox.square(
        dimension: 48,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    final error = Theme.of(context).colorScheme.error;
    PopupMenuItem<(_TrackAction, MessengerBot?)> item(
      _TrackAction action,
      IconData icon,
      String label, {
      bool destructive = false,
      bool enabled = true,
    }) =>
        PopupMenuItem(
          value: (action, null),
          enabled: enabled,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon, color: destructive ? error : null),
            title: Text(
              label,
              style: destructive ? TextStyle(color: error) : null,
            ),
          ),
        );

    final items = <PopupMenuEntry<(_TrackAction, MessengerBot?)>>[
      if (operation != null && operation.active)
        item(
          _TrackAction.cancelSync,
          RhythmoIcons.x,
          'لغو ${_syncVerb(operation.kind)}',
          enabled: sync!.canCancel(track.id),
        ),
      if (operation != null && !operation.active) ...[
        item(_TrackAction.retrySync, RhythmoIcons.arrowsClockwise,
            'تلاش دوباره برای ${_syncVerb(operation.kind)}'),
        item(_TrackAction.dismissSync, RhythmoIcons.x, 'بستن خطا'),
      ],
      if (sync != null && operation == null && location == TrackLocation.device)
        item(_TrackAction.uploadToServer, RhythmoIcons.cloudArrowUp,
            'آپلود به سرور'),
      if (offline != null && onServer && !track.isLocal)
        item(
          _TrackAction.keepOffline,
          offline.isKept(track.id)
              ? RhythmoIcons.cloudSlash
              : RhythmoIcons.cloudArrowDown,
          offline.isKept(track.id)
              ? 'حذف از آفلاین'
              : offline.isSaving(track.id)
                  ? 'در حال ذخیره برای آفلاین…'
                  : 'ذخیره برای آفلاین',
          enabled: !offline.isSaving(track.id),
        ),
      if (sync != null && operation == null && location == TrackLocation.server)
        item(
          _TrackAction.downloadToDevice,
          RhythmoIcons.cloudArrowDown,
          sync.downloadsToDevice ? 'دانلود روی دستگاه' : 'دانلود فایل',
        ),
      if (sync?.canShareAudio == true &&
          !track.fromStore &&
          track.addedBy == null &&
          track.sharedVia == null &&
          track.viaPlaylist == null)
        item(_TrackAction.shareAudio, RhythmoIcons.shareNetwork,
            'اشتراک‌گذاری فایل صوتی'),
      // What to do with the song comes first, then where it lives.
      if (widget.player.track?.id != track.id) ...[
        item(_TrackAction.playNext, RhythmoIcons.queue, 'پخش بعدی'),
        item(_TrackAction.addToQueue, RhythmoIcons.listPlus, 'افزودن به صف'),
      ],
      item(
        _TrackAction.like,
        widget.player.favorites.contains(track.id)
            ? RhythmoIcons.heartFill
            : RhythmoIcons.heart,
        widget.player.favorites.contains(track.id) ? 'نپسندیدن' : 'پسندیدن',
      ),
      if (widget.playlists != null)
        item(_TrackAction.addToPlaylist, RhythmoIcons.playlist,
            'افزودن به فهرست پخش'),
      if (widget.onEditMetadata != null)
        item(_TrackAction.editMetadata, RhythmoIcons.pencilSimple,
            'ویرایش اطلاعات آهنگ'),
      if (onServer) ...[
        if (widget.onSetPublished != null)
          item(
            _TrackAction.publish,
            RhythmoIcons.globe,
            switch (track.publishState) {
              PublishState.published => 'لغو انتشار در گنجینه',
              PublishState.pending => 'لغو درخواست انتشار',
              PublishState.rejected => 'درخواست دوباره‌ی انتشار',
              PublishState.private => 'انتشار در گنجینه',
            },
          ),
        for (final bot in widget.linkedBots)
          PopupMenuItem(
            value: (_TrackAction.sendToBot, bot),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(RhythmoIcons.paperPlaneTilt),
              title: Text('ارسال به ${bot.name}'),
            ),
          ),
      ],
      if (onDevice && widget.onRemoveFromDevice != null && operation == null)
        item(_TrackAction.removeFromDevice, RhythmoIcons.deviceMobile,
            'حذف از دستگاه',
            destructive: location == TrackLocation.device),
      if (onServer && widget.onDelete != null)
        item(
          _TrackAction.delete,
          RhythmoIcons.trash,
          location == TrackLocation.synced ? 'حذف از سرور' : 'حذف آهنگ',
          destructive: true,
        ),
    ];
    if (items.isEmpty) return null;
    return PopupMenuButton<(_TrackAction, MessengerBot?)>(
      tooltip: 'اقدامات آهنگ',
      onSelected: (choice) {
        switch (choice) {
          case (_TrackAction.playNext || _TrackAction.addToQueue, _):
            _enqueue(context, track, next: choice.$1 == _TrackAction.playNext);
          case (_TrackAction.addToPlaylist, _):
            _addToPlaylist(context, track);
          case (_TrackAction.sendToBot, final bot?):
            widget.onSendToBot?.call(track, bot);
          case (_TrackAction.delete, _):
            widget.onDelete?.call(track);
          case (_TrackAction.editMetadata, _):
            widget.onEditMetadata?.call(track);
          case (_TrackAction.like, _):
            _like(context, track);
          case (_TrackAction.keepOffline, _):
            _keepOffline(context, offline!, track);
          case (_TrackAction.publish, _):
            final state = track.publishState;
            widget.onSetPublished?.call(
                track,
                state != PublishState.published &&
                    state != PublishState.pending);
          case (_TrackAction.uploadToServer, _):
            sync?.upload(track);
          case (_TrackAction.shareAudio, _):
            _shareAudio([track]);
          case (_TrackAction.downloadToDevice, _):
            sync?.download(track);
          case (_TrackAction.removeFromDevice, _):
            widget.onRemoveFromDevice?.call(track);
          case (_TrackAction.retrySync, _):
            sync?.retry(track.id);
          case (_TrackAction.cancelSync, _):
            sync?.cancel(track.id);
          case (_TrackAction.dismissSync, _):
            sync?.dismiss(track.id);
          case (_TrackAction.sendToBot, null):
            break;
        }
      },
      itemBuilder: (context) => items,
    );
  }

  Future<void> _keepOffline(
      BuildContext context, OfflineSongs offline, Track track) async {
    final messenger = ScaffoldMessenger.of(context);
    if (offline.isKept(track.id)) {
      await offline.forget(track);
      return;
    }
    final kept = await offline.keep(track);
    messenger.showSnackBar(SnackBar(
      content: Text(kept
          ? 'برای پخش بدون اینترنت ذخیره شد.'
          : 'ذخیره برای آفلاین ممکن نشد.'),
    ));
  }

  Future<void> _like(BuildContext context, Track track) async {
    final messenger = ScaffoldMessenger.of(context);
    if (await widget.player.favorites.toggleTrack(track) ==
        TrackLikeResult.failed) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
            const SnackBar(content: Text('پسندیدن ثبت نشد. دوباره تلاش کن.')));
    }
  }

  Future<void> _enqueue(BuildContext context, Track track,
      {required bool next}) async {
    final playing = widget.player.track != null;
    await widget.player.enqueue(track, next: next);
    if (!context.mounted || !playing) return;
    _message(
        context,
        next
            ? '«${track.title}» بعد از این آهنگ پخش می‌شود.'
            : '«${track.title}» به آخر صف رفت.');
  }

  Future<void> _addToPlaylist(BuildContext context, Track track) async {
    final controller = widget.playlists;
    if (controller == null) return;
    await addTrackToPlaylist(context, controller, track);
  }

  void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Whether the lecture section, and which of its topics, are open; kept
  /// for the session like the sort.
  static bool _sessionLecturesOpen = false;
  static final Set<String> _sessionOpenTopics = {};

  void _toggleLectures() =>
      setState(() => _sessionLecturesOpen = !_sessionLecturesOpen);

  void _toggleTopic(String key) => setState(() {
        if (!_sessionOpenTopics.remove(key)) _sessionOpenTopics.add(key);
      });

  Widget _row(BuildContext context, List<Track> list, int index) {
    final track = list[index];
    return _TrackRow(
      track: track,
      current: widget.player.track?.id == track.id,
      selected: _selectedIds.contains(track.id),
      selecting: _selectedIds.isNotEmpty,
      onLongPress: () => _toggleSelection(track),
      onTap: () {
        if (_selectedIds.isNotEmpty) {
          _toggleSelection(track);
        } else {
          widget.onPlay?.call();
          widget.player.playTapped(list, index);
        }
      },
      actions: _actionsFor(context, track),
      sync: widget.sync?.operationFor(track.id),
      sourceLabel: widget.asSliver ? 'موسیقی من' : null,
      liked: widget.player.favorites.contains(track.id),
      likeCount: widget.player.favorites.countFor(track),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tracks = _sortedTracks;
    // Back clears the selection first instead of leaving the screen, or the
    // app when this is its first screen.
    return PopScope(
      canPop: _selectedIds.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIds.isNotEmpty) setState(_selectedIds.clear);
      },
      child: widget.asSliver
          ? SliverMainAxisGroup(slivers: [
              if (_selectedIds.isNotEmpty) _selectionHeader(tracks),
              _trackRows(tracks),
            ])
          : _buildList(context, tracks),
    );
  }

  Widget _selectionHeader(List<Track> tracks) => SliverPersistentHeader(
        pinned: true,
        delegate: _SelectionBarDelegate(_selectionBar(tracks)),
      );

  Widget _trackRows(List<Track> tracks) => ListenableBuilder(
        listenable: Listenable.merge(
            [widget.player.currentTrackChanges, widget.player.favorites]),
        builder: (context, _) => SliverList.separated(
          itemCount: tracks.length,
          separatorBuilder: (_, __) => const _RowHairline(),
          itemBuilder: (context, index) => _row(context, tracks, index),
        ),
      );

  Widget _buildList(BuildContext context, List<Track> sorted) {
    // Lectures imported from the archive come by the hundred, so in the
    // library they fold into one section, by topic, instead of burying the
    // music.
    final collapse = widget.collapseLectures;
    final tracks =
        collapse ? sorted.where((t) => !isLecture(t)).toList() : sorted;
    final topics = collapse
        ? lectureTopics(sorted.where(isLecture).toList())
        : const <TrackGroup>[];
    return _TabScrollView(
      nested: widget.nested,
      slivers: [
        if (_selectedIds.isNotEmpty) _selectionHeader(tracks),
        SliverToBoxAdapter(
          child: Column(
            children: [
              if (widget.top case final top?) top,
              if (widget.deviceNotice case final notice?)
                _DeviceStatusBanner(notice: notice),
              if (!widget.filterable)
                _PlayAllHeader(
                  count: tracks.length,
                  onPlay: () =>
                      _playLibraryTracks(context, widget.player, tracks),
                  onShuffle: () => _playLibraryTracks(
                      context, widget.player, tracks,
                      shuffle: true),
                )
              else ...[
                _TrackListHeader(
                  total: collapse ? tracks.length : widget.tracks.length,
                  sort: _sort,
                  onSort: _setSort,
                  onShuffle: tracks.isEmpty
                      ? null
                      : () => _playLibraryTracks(context, widget.player, tracks,
                          shuffle: true),
                ),
              ],
            ],
          ),
        ),
        if (topics.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _LecturesHeader(
              sessions: topics.fold(0, (n, t) => n + t.tracks.length),
              topics: topics.length,
              open: _sessionLecturesOpen,
              onToggle: _toggleLectures,
            ),
          ),
          if (_sessionLecturesOpen)
            for (final topic in topics) ...[
              SliverToBoxAdapter(
                child: _LectureTopicHeader(
                  topic: topic,
                  open: _sessionOpenTopics.contains(topic.key),
                  onToggle: () => _toggleTopic(topic.key),
                ),
              ),
              if (_sessionOpenTopics.contains(topic.key))
                ListenableBuilder(
                  listenable: Listenable.merge([
                    widget.player.currentTrackChanges,
                    widget.player.favorites
                  ]),
                  builder: (context, _) => SliverPadding(
                    padding: const EdgeInsetsDirectional.only(start: 16),
                    sliver: SliverList.separated(
                      itemCount: topic.tracks.length,
                      separatorBuilder: (_, __) => const _RowHairline(),
                      itemBuilder: (context, index) =>
                          _row(context, topic.tracks, index),
                    ),
                  ),
                ),
            ],
          if (tracks.isNotEmpty)
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
        ],
        _trackRows(tracks),
      ],
    );
  }
}

/// The folded lecture section's title: how many sessions in how many
/// topics, opened and closed with a tap.
class _LecturesHeader extends StatelessWidget {
  const _LecturesHeader({
    required this.sessions,
    required this.topics,
    required this.open,
    required this.onToggle,
  });

  final int sessions;
  final int topics;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      expanded: open,
      child: ListTile(
        onTap: onToggle,
        minTileHeight: 56,
        contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 12),
        horizontalTitleGap: 12,
        leading: SizedBox.square(
          dimension: 48,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: RhythmoRadii.control,
            ),
            child: Icon(RhythmoIcons.microphoneStage,
                color: colors.onSecondaryContainer),
          ),
        ),
        title: const Text('سخنرانی‌ها', maxLines: 1),
        subtitle: Text(
          '${persianDigits(sessions)} جلسه در ${persianDigits(topics)} موضوع',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
        trailing: _Caret(open: open),
      ),
    );
  }
}

/// One lecture topic inside the open section, folded until tapped.
class _LectureTopicHeader extends StatelessWidget {
  const _LectureTopicHeader({
    required this.topic,
    required this.open,
    required this.onToggle,
  });

  final TrackGroup topic;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      expanded: open,
      child: ListTile(
        onTap: onToggle,
        dense: true,
        contentPadding: const EdgeInsetsDirectional.only(start: 24, end: 12),
        title: Text(
          topic.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
          '${persianDigits(topic.tracks.length)} جلسه',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        trailing: _Caret(open: open),
      ),
    );
  }
}

/// Points down while folded and up while open.
class _Caret extends StatelessWidget {
  const _Caret({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: open ? 0.5 : 0,
        duration: RhythmoMotion.of(context, RhythmoMotion.quick),
        child: Icon(RhythmoIcons.caretDown,
            size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}

/// Keeps the selection bar pinned while the list scrolls under it.
class _SelectionBarDelegate extends SliverPersistentHeaderDelegate {
  _SelectionBarDelegate(this.child);

  static const double height = 56;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
          BuildContext context, double shrinkOffset, bool overlapsContent) =>
      child;

  @override
  bool shouldRebuild(_SelectionBarDelegate oldDelegate) =>
      child != oldDelegate.child;
}

/// The scrolling body of a library tab: below the pinned header's overlap,
/// centered at most 880 px wide, with room at the end for the add button
/// and the mini player so they never cover the last row.
class _TabScrollView extends StatelessWidget {
  const _TabScrollView({required this.slivers, this.nested = true});

  static const double _maxWidth = 880;
  final List<Widget> slivers;

  /// Under the library's NestedScrollView header; a screen of its own
  /// has nothing to inject.
  final bool nested;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth >= 900
            ? ((constraints.maxWidth - _maxWidth) / 2).clamp(40.0, 10000.0)
            : 16.0;
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (nested)
              SliverOverlapInjector(
                handle:
                    NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              ),
            SliverPadding(
              // With extendBody, Scaffold exposes the measured mini-player
              // height through MediaQuery.padding. Also clear the 56px FAB,
              // its 16px margin and a 24px gap above its touch target.
              padding: EdgeInsets.fromLTRB(
                  side, 12, side, MediaQuery.paddingOf(context).bottom + 96),
              sliver: SliverMainAxisGroup(slivers: slivers),
            ),
          ],
        );
      },
    );
  }
}

/// «N آهنگ» with sorting and shuffle, above the track list.
class _TrackListHeader extends StatelessWidget {
  const _TrackListHeader({
    required this.total,
    required this.sort,
    required this.onSort,
    required this.onShuffle,
  });

  final int total;
  final TrackSort sort;
  final ValueChanged<TrackSort> onSort;
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 0, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${persianDigits(total)} آهنگ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          PopupMenuButton<TrackSort>(
            tooltip: 'مرتب‌سازی: ${sort.label}',
            onSelected: onSort,
            icon: const Icon(RhythmoIcons.sortAscending),
            itemBuilder: (context) => [
              for (final option in TrackSort.values)
                CheckedPopupMenuItem(
                  value: option,
                  checked: option == sort,
                  child: Text(option.label),
                ),
            ],
          ),
          TextButton.icon(
            onPressed: onShuffle,
            icon: const Icon(RhythmoIcons.shuffle, size: 20),
            label: const Text('پخش تصادفی'),
          ),
        ],
      ),
    );
  }
}

/// One track: artwork, title, then the artist.
class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.current,
    required this.onTap,
    required this.actions,
    this.sync,
    this.sourceLabel,
    this.selected = false,
    this.selecting = false,
    this.onLongPress,
    this.liked = false,
    this.likeCount = 0,
  });

  final Track track;
  final String? sourceLabel;

  /// Whether the listener likes it, and how many listeners do; shown with
  /// whether it is published (#284).
  final bool liked;
  final int likeCount;

  /// The track's upload, while queued, running or failed.
  final SyncOperation? sync;

  /// Whether this is the track in the player.
  final bool current;
  final VoidCallback onTap;
  final Widget? actions;
  final bool selected;
  final bool selecting;
  final VoidCallback? onLongPress;

  Future<void> _openContextMenu(BuildContext context, Offset position) async {
    final menu = actions;
    if (menu is! PopupMenuButton<(_TrackAction, MessengerBot?)>) return;
    final overlay =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final point = overlay.globalToLocal(position);
    final choice = await showMenu<(_TrackAction, MessengerBot?)>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(point.dx, point.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: menu.itemBuilder(context),
    );
    if (!context.mounted) return;
    if (choice != null) menu.onSelected?.call(choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final artist = track.artist?.trim();
    final secondary = theme.textTheme.bodySmall
        ?.copyWith(color: colors.onSurfaceVariant, height: 1.3);
    // Offline, a cloud song not kept on this device is dimmed, and a tap
    // says why instead of failing in the player (#405).
    final availability =
        OfflinePlaybackScope.maybeOf(context)?.availability(track) ??
            PlaybackAvailability.ready;
    final playable = availability == PlaybackAvailability.ready;
    final row = _buildRow(
        context,
        theme,
        colors,
        artist,
        secondary,
        playable || selecting
            ? onTap
            : () => ScaffoldMessenger.maybeOf(context)
              ?..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                  content: Text(availability == PlaybackAvailability.checking
                      ? offlineCheckingMessage
                      : offlineUnavailableMessage))),
        availability: availability);
    return playable ? row : Opacity(opacity: 0.8, child: row);
  }

  Widget _buildRow(BuildContext context, ThemeData theme, ColorScheme colors,
      String? artist, TextStyle? secondary, VoidCallback onTap,
      {required PlaybackAvailability availability}) {
    final wide = MediaQuery.sizeOf(context).width >= 920;
    return CallbackShortcuts(
      bindings: {
        if (onLongPress != null)
          const SingleActivator(LogicalKeyboardKey.space): onLongPress!,
      },
      child: GestureDetector(
        onSecondaryTapUp: (details) =>
            _openContextMenu(context, details.globalPosition),
        // The row is one tap target, so it carries the song's name; the
        // title text below stays out of the tree so it is read only once.
        child: Semantics(
          selected: selected,
          label: track.title,
          child: ListTile(
            selected: selecting ? selected : current,
            onTap: onTap,
            onLongPress: onLongPress,
            minTileHeight: 64,
            // Keep the two text lines compact while allowing larger text to grow.
            minVerticalPadding: 6,
            contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 0),
            horizontalTitleGap: 12,
            leading: selecting
                ? SizedBox.square(
                    dimension: 48,
                    child: Checkbox(
                        value: selected, onChanged: (_) => onLongPress?.call()),
                  )
                : _HoverPlay(
                    enabled: wide && !current,
                    child: _TrackArtwork(
                        track: track, current: current, sync: sync),
                  ),
            title: Row(
              children: [
                if (current) ...[
                  Semantics(
                    label: 'در حال پخش',
                    child: Icon(RhythmoIcons.waveformFill,
                        size: 18, color: colors.primary),
                  ),
                  const SizedBox(width: 4),
                ],
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // Regular, as every list title; the playing one is
                      // medium and ember.
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: current ? FontWeight.w500 : FontWeight.w400,
                        color: current ? colors.primary : colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            subtitle: switch (sync) {
              SyncOperation(phase: SyncPhase.failed, :final error?) => Text(
                  syncErrorMessage(error),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary?.copyWith(color: colors.error),
                ),
              SyncOperation(preparing: true) => Text(
                  'در حال آماده‌سازی فایل…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary?.copyWith(color: colors.primary),
                ),
              SyncOperation(:final kind, :final phase, :final progress) => Text(
                  phase == SyncPhase.queued
                      ? 'در صف ${_syncVerb(kind)}'
                      : 'در حال ${_syncVerb(kind)} ${persianDigits((progress * 100).round())}٪',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondary?.copyWith(color: colors.primary),
                ),
              null => Row(
                  children: [
                    TrackSyncMark(
                        location: locationOf(track),
                        offlineUnavailable:
                            availability == PlaybackAvailability.needsInternet,
                        offlineChecking:
                            availability == PlaybackAvailability.checking),
                    Flexible(
                      child: Text(
                        artist == null || artist.isEmpty
                            ? 'خواننده نامشخص'
                            : artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: secondary,
                      ),
                    ),
                    if (sourceLabel case final source?)
                      Text(' · $source', style: secondary),
                    _LikeBadges(
                      published: track.published,
                      pending: track.publishState == PublishState.pending,
                      liked: liked,
                      likeCount: likeCount,
                      style: secondary,
                    ),
                  ],
                ),
            },
            trailing: actions,
          ),
        ),
      ),
    );
  }
}

/// On a pointer device, a play mark over the cover while the row is hovered.
class _HoverPlay extends StatefulWidget {
  const _HoverPlay({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  State<_HoverPlay> createState() => _HoverPlayState();
}

class _HoverPlayState extends State<_HoverPlay> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Stack(
        alignment: Alignment.center,
        children: [
          widget.child,
          if (_hover)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: RhythmoColors.background.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(RhythmoRadii.sm),
                ),
                child: const SizedBox.square(
                  dimension: 48,
                  child: Icon(RhythmoIcons.playFill,
                      size: 20, color: RhythmoColors.onBrand),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Before the artist: whether the song has a copy in the account's cloud.
/// A synced song shows a small cloud with a check; a song that lives only
/// on this phone says so in a small label. The app knows from the copies a
/// row stands for: an uploaded copy on the server makes it synced.
class TrackSyncMark extends StatelessWidget {
  const TrackSyncMark({
    super.key,
    required this.location,
    this.offlineUnavailable = false,
    this.offlineChecking = false,
  });

  final TrackLocation location;
  final bool offlineUnavailable;
  final bool offlineChecking;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (offlineChecking) {
      return const Padding(
        padding: EdgeInsetsDirectional.only(end: RhythmoSpace.xs),
        child: Text('در حال بررسی'),
      );
    }
    if (offlineUnavailable) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: RhythmoSpace.xs),
        child: Tooltip(
          message: offlineUnavailableMessage,
          child: Semantics(
            label: 'نیازمند اینترنت',
            excludeSemantics: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(RhythmoRadii.bar),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'نیازمند اینترنت',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: colors.onErrorContainer, height: 1.5),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (location == TrackLocation.device) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: RhythmoSpace.xs + 2),
        child: Semantics(
          label: 'فقط روی گوشی',
          excludeSemantics: true,
          child: DecoratedBox(
            key: const ValueKey('device-only-label'),
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(RhythmoRadii.bar),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                'فقط روی گوشی',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: colors.onSecondaryContainer, height: 1.5),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: RhythmoSpace.xs),
      child: Tooltip(
        message: 'در فضای ابری',
        child: Semantics(
          label: 'در فضای ابری',
          child: Icon(RhythmoIcons.cloudCheck,
              key: const ValueKey('cloud-mark'),
              size: 14,
              color: colors.secondary),
        ),
      ),
    );
  }
}

/// Small marks after the artist: published to the store, and the heart
/// with how many listeners like the song (filled when the listener does).
class _LikeBadges extends StatelessWidget {
  const _LikeBadges({
    required this.published,
    this.pending = false,
    required this.liked,
    required this.likeCount,
    this.style,
  });

  final bool published;

  /// Publishing waits for an admin's approval (#322).
  final bool pending;
  final bool liked;
  final int likeCount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (!published && !pending && !liked && likeCount == 0) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).colorScheme;
    final labels = [
      if (published) 'منتشرشده',
      if (pending) 'در انتظار تأیید مدیر',
      if (liked) 'پسندیده‌ای',
      if (likeCount > 0) '${persianDigits(likeCount)} پسند',
    ];
    return Semantics(
      label: labels.join('، '),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (published) ...[
            const SizedBox(width: RhythmoSpace.sm),
            Icon(RhythmoIcons.globe, size: 14, color: colors.secondary),
          ],
          if (pending) ...[
            const SizedBox(width: RhythmoSpace.sm),
            Tooltip(
              message: 'در انتظار تأیید مدیر',
              child: Icon(RhythmoIcons.clockCounterClockwise,
                  size: 14, color: style?.color),
            ),
          ],
          if (liked || likeCount > 0) ...[
            const SizedBox(width: RhythmoSpace.sm),
            Icon(liked ? RhythmoIcons.heartFill : RhythmoIcons.heart,
                size: 14, color: liked ? colors.primary : style?.color),
            if (likeCount > 0) ...[
              const SizedBox(width: RhythmoSpace.xxs),
              Text(persianDigits(likeCount), style: style),
            ],
          ],
        ],
      ),
    );
  }
}

/// A rounded artwork square with a small badge saying where the track is:
/// on the device, on the server, on both, being transferred, or failed.
class _TrackArtwork extends StatelessWidget {
  const _TrackArtwork({required this.track, required this.current, this.sync});

  final Track track;
  final bool current;
  final SyncOperation? sync;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final location = locationOf(track);
    final (where, Widget badge) = switch (sync) {
      SyncOperation(:final kind, phase: SyncPhase.failed) => (
          '${_syncVerb(kind)} ناموفق',
          Icon(RhythmoIcons.warningCircle, size: 13, color: colors.error),
        ),
      SyncOperation(:final kind, :final phase, :final progress) => (
          phase == SyncPhase.queued
              ? 'در صف ${_syncVerb(kind)}'
              : 'در حال ${_syncVerb(kind)}',
          SizedBox.square(
            dimension: 13,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              value:
                  phase == SyncPhase.running && progress > 0 ? progress : null,
            ),
          ),
        ),
      null => switch ((location, track.importedFrom)) {
          (TrackLocation.device, _) => (
              'فقط روی دستگاه',
              Icon(RhythmoIcons.deviceMobile,
                  size: 13, color: colors.onSurfaceVariant),
            ),
          (TrackLocation.synced, _) => (
              'روی دستگاه و سرور',
              Icon(RhythmoIcons.checkCircle, size: 13, color: colors.primary),
            ),
          (TrackLocation.server, final String from) => (
              'از $from',
              Icon(RhythmoIcons.robot,
                  size: 13, color: colors.onSurfaceVariant),
            ),
          (TrackLocation.server, _) => (
              'روی سرور',
              Icon(RhythmoIcons.cloud,
                  size: 13, color: colors.onSurfaceVariant),
            ),
        },
    };
    // The usual places, on the server or on both, need no mark on every
    // row; only what asks for attention gets a badge. The place is still
    // named on hover and to screen readers.
    // Where the song lives is said in words beside the artist
    // ([TrackSyncMark]); the artwork only marks transfers and bot imports.
    final quiet = sync == null &&
        switch ((location, track.importedFrom)) {
          (TrackLocation.server, final String _) => false,
          _ => true,
        };
    return SizedBox.square(
      dimension: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: current
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(RhythmoRadii.sm),
            ),
            child: TrackCover(
                track: track,
                radius: RhythmoRadii.sm,
                child: Icon(
                  RhythmoIcons.musicNote,
                  color: current
                      ? colors.onPrimaryContainer
                      : colors.onSurfaceVariant,
                )),
          ),
          if (quiet)
            Positioned.fill(
              child: Tooltip(
                message: where,
                child: Semantics(label: where, child: const SizedBox.expand()),
              ),
            ),
          if (!quiet)
            PositionedDirectional(
              end: -4,
              bottom: -4,
              child: Tooltip(
                message: where,
                child: Semantics(
                  label: where,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: badge,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeviceNotice {
  const _DeviceNotice({
    required this.icon,
    required this.message,
    required this.actionLabel,
  });

  final IconData icon;
  final String message;
  final String actionLabel;

  static _DeviceNotice? fromStatus(
    LocalAudioViewStatus status,
    bool supported,
  ) {
    if (!supported || status == LocalAudioViewStatus.loaded) return null;
    return switch (status) {
      LocalAudioViewStatus.permissionDenied => const _DeviceNotice(
          icon: RhythmoIcons.folderSimpleDashed,
          message: 'برای نمایش آهنگ‌های دستگاه، اجازهٔ دسترسی صوتی لازم است.',
          actionLabel: 'از تنظیمات دستگاه اجازه بده',
        ),
      LocalAudioViewStatus.error => const _DeviceNotice(
          icon: RhythmoIcons.warningCircle,
          message:
              'خواندن آهنگ‌های دستگاه ناموفق بود؛ آهنگ‌های سرور همچنان دیده می‌شوند.',
          actionLabel: 'صفحه را پایین بکش',
        ),
      LocalAudioViewStatus.unsupported => null,
      LocalAudioViewStatus.idle ||
      LocalAudioViewStatus.loading =>
        const _DeviceNotice(
          icon: RhythmoIcons.arrowsClockwise,
          message: 'در حال بررسی آهنگ‌های روی دستگاه…',
          actionLabel: 'Library یکپارچه می‌ماند',
        ),
      LocalAudioViewStatus.loaded => null,
    };
  }
}

class _DeviceStatusBanner extends StatelessWidget {
  const _DeviceStatusBanner({required this.notice});

  final _DeviceNotice notice;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: GlassSurface(
        blur: 8,
        radius: 16,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(notice.icon, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                notice.message,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              notice.actionLabel,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportsInProgress extends StatelessWidget {
  const _ImportsInProgress({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1
                  ? 'یک فایل در حال اضافه شدن است…'
                  : '${persianDigits(count)} فایل در حال اضافه شدن است…',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// An empty or failed state of a library list, drawn as the shared
/// [RhythmoStateView]; a cloud or warning icon makes it an error.
class _LibraryState extends StatelessWidget {
  const _LibraryState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) =>
      icon == RhythmoIcons.cloudSlash || icon == RhythmoIcons.warningCircle
          ? RhythmoStateView.error(
              icon: icon, title: title, message: message, action: action)
          : RhythmoStateView(
              icon: icon, title: title, message: message, action: action);
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({
    this.deviceNotice,
    required this.showsDeviceMusic,
    required this.onUpload,
  });

  final _DeviceNotice? deviceNotice;

  /// Whether this platform can list the device's own music (Android); the
  /// web has no device library, so it only talks about uploading.
  final bool showsDeviceMusic;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (deviceNotice case final notice?) ...[
          _DeviceStatusBanner(notice: notice),
          const SizedBox(height: 16),
        ],
        _LibraryState(
          icon: RhythmoIcons.musicNotes,
          title: '«موسیقی من» خالی است',
          message: showsDeviceMusic
              ? 'آهنگ‌هایت را آپلود کن تا همه‌جا در دسترس باشند؛ آهنگ‌های گوشی هم بعد از دادن اجازه همین‌جا می‌آیند.'
              : 'آهنگ‌هایت را آپلود کن تا روی وب و گوشی در دسترس باشند.',
          action: FilledButton.icon(
            onPressed: onUpload,
            icon: const Icon(RhythmoIcons.uploadSimple),
            label: const Text('آپلود آهنگ'),
          ),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: _LibraryState(
        icon: RhythmoIcons.cloudSlash,
        title: '«موسیقی من» دریافت نشد',
        message: 'اتصال اینترنت را بررسی کن و دوباره تلاش کن.',
        action: FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(RhythmoIcons.arrowsClockwise),
          label: const Text('تلاش دوباره'),
        ),
      ),
    );
  }
}

/// What a track is found by: its title, artist, album and filename.
List<String?> _searchFields(Track track) => [
      track.title,
      track.artist,
      track.album,
      track.albumArtist,
      track.fileName,
    ];

/// «N آهنگ» with play-all and shuffle, above a list kept in its order.
class _PlayAllHeader extends StatelessWidget {
  const _PlayAllHeader({
    required this.count,
    required this.onPlay,
    required this.onShuffle,
  });

  final int count;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 0, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${persianDigits(count)} آهنگ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          FilledButton.icon(
            style: rhythmoPlayStyle(context),
            onPressed: count == 0 ? null : onPlay,
            icon: const Icon(RhythmoIcons.playFill),
            label: const Text('پخش همه'),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'پخش تصادفی',
            onPressed: count == 0 ? null : onShuffle,
            icon: const Icon(RhythmoIcons.shuffle),
          ),
        ],
      ),
    );
  }
}

/// «اخیراً پخش‌شده»: what the account played on any device, most recent
/// first, with the library's row actions.
class RecentlyPlayedScreen extends StatelessWidget {
  const RecentlyPlayedScreen({
    super.key,
    required this.recent,
    required this.changes,
    required this.tracks,
    required this.player,
    required this.list,
  });

  final RecentlyPlayedController recent;

  /// The library's changes, which the rows reflect.
  final Listenable changes;
  final List<Track> Function() tracks;
  final PlayerController player;

  /// The rows, given the tracks to show.
  final Widget Function(List<Track> tracks) list;

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(RhythmoIcons.clockCounterClockwise),
        title: const Text('پاک کردن تاریخچهٔ پخش؟'),
        content: const Text(
            'فهرست «اخیراً پخش‌شده» روی همهٔ دستگاه‌هایت خالی می‌شود. آهنگ‌ها سر جایشان می‌مانند.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('پاک کردن'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final cleared = await recent.clearAll();
    if (cleared || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('پاک کردن تاریخچه ناموفق بود. دوباره تلاش کن.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([recent, changes]),
      builder: (context, _) {
        final shown = tracks();
        Widget state(Widget child) => RefreshIndicator(
              onRefresh: recent.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 56, 24, 128),
                children: [child],
              ),
            );
        final Widget body;
        if (shown.isNotEmpty) {
          body = RefreshIndicator(
            onRefresh: recent.load,
            child: list(shown),
          );
        } else {
          body = switch (recent.status) {
            RecentlyPlayedStatus.loading => const Center(
                child: CircularProgressIndicator(
                    semanticsLabel: 'در حال دریافت تاریخچه'),
              ),
            RecentlyPlayedStatus.error => state(_LibraryState(
                icon: RhythmoIcons.cloudSlash,
                title: 'تاریخچه دریافت نشد',
                message: 'اتصال اینترنت را بررسی کن و دوباره تلاش کن.',
                action: FilledButton.icon(
                  onPressed: recent.load,
                  icon: const Icon(RhythmoIcons.arrowsClockwise),
                  label: const Text('تلاش دوباره'),
                ),
              )),
            RecentlyPlayedStatus.loaded => state(const _LibraryState(
                icon: RhythmoIcons.clockCounterClockwise,
                title: 'هنوز آهنگی پخش نشده',
                message:
                    'هر آهنگی که دست‌کم نیم دقیقه بشنوی این‌جا می‌آید؛ روی وب و اندروید یکسان.',
              )),
          };
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('اخیراً پخش‌شده'),
            actions: [
              if (shown.isNotEmpty)
                IconButton(
                  tooltip: 'پاک کردن تاریخچه',
                  onPressed: () => _confirmClear(context),
                  icon: const Icon(RhythmoIcons.trash),
                ),
              const SizedBox(width: 8),
            ],
          ),
          bottomNavigationBar: MiniPlayer(player: player),
          body: RhythmoBackdrop(child: body),
        );
      },
    );
  }
}

/// One search over the whole library: the account's tracks (title, artist,
/// album and filename), its playlists and the public popular playlists,
/// grouped. Matching ignores case, diacritics, ZWNJ and the Arabic forms of
/// Persian letters, see [normalizeForSearch]. It runs on the lists the app
/// already has, so results appear as you type, even offline.
class LibrarySearchScreen extends StatefulWidget {
  const LibrarySearchScreen({
    super.key,
    this.embedded = false,
    this.onBack,
    required this.changes,
    required this.tracks,
    required this.libraryTracks,
    this.libraryRows,
    this.onOpenLibrary,
    this.sync,
    required this.player,
    this.playlists,
    this.onSharedSaved,
    this.recentSearches,
    this.store,
    this.onOpenStore,
  });

  /// Embedded in the app shell, without a second player or app bar.
  final bool embedded;

  /// Returns from header-launched search to the primary library.
  final VoidCallback? onBack;
  final VoidCallback? onOpenLibrary;
  final LibrarySyncController? sync;

  /// گنجینه, for «داغ در گنجینه» and matching public songs.
  final StoreController? store;

  /// Opens گنجینه, from «همه».
  final VoidCallback? onOpenStore;

  /// Changes to the tracks, which the results follow.
  final Listenable changes;

  /// The unified library: the account's tracks and the device's music.
  final List<Track> Function() tracks;

  /// The account's own tracks, for adding to a playlist opened from here.
  final List<Track> Function() libraryTracks;
  final Widget Function(List<Track>, VoidCallback)? libraryRows;
  final PlayerController player;

  /// Null without playlists, which then aren't searched.
  final PlaylistsController? playlists;
  final VoidCallback? onSharedSaved;

  /// Shown while the field is empty; null remembers nothing.
  final RecentSearchesController? recentSearches;

  @override
  State<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends State<LibrarySearchScreen> {
  final TextEditingController _field = TextEditingController();
  String _query = '';
  Timer? _storeTimer;
  StoreListing<Track>? _storeMatches;

  void _scheduleStoreSearch(String query) {
    _storeTimer?.cancel();
    _storeMatches?.dispose();
    _storeMatches = null;
    final term = query.trim();
    if (term.isEmpty || widget.store == null) return;
    final listing = widget.store!.queryTracks(term);
    _storeMatches = listing;
    _storeTimer = Timer(StoreController.searchDelay, () {
      if (mounted && identical(_storeMatches, listing)) {
        unawaited(listing.ensureLoaded());
      }
    });
  }

  void _setQuery(String query) {
    _scheduleStoreSearch(query);
    setState(() => _query = query);
  }

  @override
  void initState() {
    super.initState();
    final playlists = widget.playlists;
    if (playlists == null) return;
    // After the first frame: loading notifies the playlists tab, which
    // must not rebuild while this screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (playlists.status != PlaylistsStatus.loaded) playlists.load();
      if (playlists.popularStatus != PlaylistsStatus.loaded) {
        playlists.loadPopular();
      }
    });
  }

  @override
  void dispose() {
    _storeTimer?.cancel();
    _storeMatches?.dispose();
    _field.dispose();
    super.dispose();
  }

  void _clear() {
    _field.clear();
    _setQuery('');
  }

  /// Remembers the current search once it led somewhere.
  void _remember() => widget.recentSearches?.add(_query);

  void _runRecent(String query) {
    _field.text = query;
    _field.selection = TextSelection.collapsed(offset: query.length);
    _setQuery(query);
    _remember();
  }

  Future<void> _openPlaylist(Playlist playlist) async {
    _remember();
    final controller = widget.playlists!;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PlaylistDetailScreen(
        playlistId: playlist.id,
        controller: controller,
        libraryTracks: widget.libraryTracks(),
        player: widget.player,
      ),
    ));
    if (mounted) controller.load();
  }

  Future<void> _openPopular(PublicPlaylist playlist) async {
    _remember();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SharedPlaylistScreen(
        shareToken: playlist.shareToken,
        controller: widget.playlists!,
        player: widget.player,
        onSaved: widget.onSharedSaved,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final playlists = widget.playlists;
    final searchBody = LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth >= 900
            ? ((constraints.maxWidth - 880) / 2).clamp(40.0, 10000.0)
            : 16.0;
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(side, 8, side, 8),
              // One node for the whole bar, so a screen reader finds a
              // labelled 48 px field rather than a bare tap area.
              child: MergeSemantics(
                child: SearchBar(
                  constraints: const BoxConstraints(minHeight: 48),
                  controller: _field,
                  autoFocus: true,
                  hintText: 'آهنگ، خواننده، آلبوم یا فهرست پخش',
                  leading: const Icon(RhythmoIcons.magnifyingGlass),
                  textInputAction: TextInputAction.search,
                  trailing: [
                    if (_query.isNotEmpty)
                      IconButton(
                        tooltip: 'پاک کردن جست‌وجو',
                        onPressed: _clear,
                        icon: const Icon(RhythmoIcons.x),
                      ),
                  ],
                  onChanged: _setQuery,
                  onSubmitted: (_) => _remember(),
                ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  widget.changes,
                  widget.player,
                  if (playlists != null) playlists,
                  if (_storeMatches case final matches?) matches,
                  if (widget.recentSearches case final recent?) recent,
                ]),
                builder: (context, _) => _results(context, side),
              ),
            ),
          ],
        );
      },
    );
    if (widget.embedded) {
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 24, 4),
              child: Row(
                children: [
                  if (widget.onBack != null)
                    IconButton(
                      tooltip: 'بازگشت به موسیقی من',
                      onPressed: widget.onBack,
                      icon: const BackButtonIcon(),
                    ),
                  Expanded(
                    child: Text('جست‌وجو',
                        style: Theme.of(context).textTheme.headlineMedium),
                  ),
                ],
              ),
            ),
            Expanded(child: searchBody),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('جست‌وجو')),
      bottomNavigationBar: MiniPlayer(player: widget.player),
      body: RhythmoBackdrop(child: searchBody),
    );
  }

  Widget _results(BuildContext context, double side) {
    Widget centered(Widget child) => ListView(
          padding: EdgeInsets.fromLTRB(side + 8, 48, side + 8, 128),
          children: [child],
        );
    if (normalizeForSearch(_query).isEmpty) {
      final recent = widget.recentSearches?.items ?? const <String>[];
      // Something to find while nothing is typed: what is hot in گنجینه
      // and the public playlists, both as rails (#448). No genre tiles.
      final popular = widget.playlists?.popular ?? const <PublicPlaylist>[];
      final browse = [
        if (widget.store case final store?)
          StoreCarousel(
            key: const ValueKey('search-hot'),
            controller: store,
            ranking: StoreRanking.trending,
            player: widget.player,
            title: 'داغ در گنجینه',
            numbered: true,
            onAll: widget.onOpenStore,
            padding: EdgeInsets.symmetric(horizontal: side + 8),
          ),
        if (popular.isNotEmpty)
          _PublicPlaylistRail(
            playlists: popular,
            side: side + 8,
            onOpen: _openPopular,
          ),
      ];
      if (recent.isNotEmpty || browse.isNotEmpty) {
        return ListView(
          padding: const EdgeInsets.only(bottom: 128),
          children: [
            if (recent.isNotEmpty)
              _RecentSearches(
                searches: recent,
                side: side,
                onRun: _runRecent,
                onRemove: widget.recentSearches!.remove,
                onClear: widget.recentSearches!.clear,
              ),
            ...browse,
          ],
        );
      }
      return centered(const _LibraryState(
        icon: RhythmoIcons.magnifyingGlass,
        title: 'در همهٔ موسیقی‌ات بگرد',
        message:
            'آهنگ‌ها، فهرست‌های پخش خودت و فهرست‌های محبوب، همه با یک جست‌وجو.',
      ));
    }

    final playlists = widget.playlists;
    final tracks = widget
        .tracks()
        .where((track) => matchesSearch(_query, _searchFields(track)))
        .toList(growable: false);
    final mine = [
      for (final playlist in playlists?.playlists ?? const <Playlist>[])
        if (matchesSearch(_query, [playlist.name])) playlist,
    ];
    final popular = [
      for (final playlist in playlists?.popular ?? const <PublicPlaylist>[])
        // The user's own public playlists are already among theirs.
        if (!playlist.isOwner &&
            matchesSearch(_query, [playlist.name, playlist.owner]))
          playlist,
    ];
    final mineState = playlists == null
        ? PlaylistsStatus.loaded
        : (playlists.playlists.isEmpty
            ? playlists.status
            : PlaylistsStatus.loaded);
    final popularState = playlists == null
        ? PlaylistsStatus.loaded
        : (playlists.popular.isEmpty
            ? playlists.popularStatus
            : PlaylistsStatus.loaded);
    final catalog = _storeMatches;
    final storeSongs = catalog?.items ?? const <Track>[];
    final storeWaiting = catalog != null &&
        (catalog.status == StoreStatus.idle ||
            catalog.status == StoreStatus.loading);

    if (tracks.isEmpty &&
        mine.isEmpty &&
        popular.isEmpty &&
        storeSongs.isEmpty &&
        !storeWaiting &&
        catalog?.status != StoreStatus.error &&
        mineState == PlaylistsStatus.loaded &&
        popularState == PlaylistsStatus.loaded) {
      return centered(_LibraryState(
        icon: RhythmoIcons.magnifyingGlassMinus,
        title: 'نتیجه‌ای پیدا نشد',
        message: 'عبارت دیگری را امتحان کن یا جست‌وجو را پاک کن.',
        action: OutlinedButton.icon(
          onPressed: _clear,
          icon: const Icon(RhythmoIcons.x),
          label: const Text('پاک کردن جست‌وجو'),
        ),
      ));
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          // Room for the mini player under the last result.
          padding: EdgeInsets.fromLTRB(side, 4, side, 128),
          sliver: SliverMainAxisGroup(slivers: [
            if (tracks.isNotEmpty) ...[
              _ResultsHeader(
                title: 'آهنگ‌های من',
                count: tracks.length,
                onShuffle: () => _playLibraryTracks(
                    context, widget.player, tracks,
                    shuffle: true, onReady: _remember),
              ),
              widget.libraryRows?.call(tracks, _remember) ??
                  _TrackList(
                    tracks: tracks,
                    player: widget.player,
                    playlists: widget.playlists,
                    filterable: false,
                    asSliver: true,
                    onPlay: _remember,
                  ),
            ],
            if (catalog != null) ...[
              if (storeSongs.isNotEmpty || catalog.status != StoreStatus.loaded)
                _ResultsHeader(
                    title: 'آهنگ‌های گنجینه', count: storeSongs.length),
              if (storeWaiting)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              if (catalog.status == StoreStatus.error)
                SliverToBoxAdapter(
                  child: Row(
                    children: [
                      const Expanded(
                          child: Text('جست‌وجوی گنجینه در دسترس نیست.')),
                      TextButton(
                        onPressed: catalog.refresh,
                        child: const Text('تلاش دوباره'),
                      ),
                    ],
                  ),
                ),
              SliverList.separated(
                itemCount: storeSongs.length,
                separatorBuilder: (_, __) => const _RowHairline(),
                itemBuilder: (context, index) {
                  final track = storeSongs[index];
                  return _TrackRow(
                    track: track,
                    current: widget.player.track?.id == track.id,
                    onTap: () {
                      _remember();
                      widget.player.playTapped(storeSongs, index);
                    },
                    sourceLabel: 'گنجینه',
                    actions: ListenableBuilder(
                      listenable: widget.store!,
                      builder: (context, _) {
                        final store = widget.store!;
                        final saving = store.isSaving(track);
                        final sync = widget.sync;
                        final offline = OfflineSongsScope.maybeOf(context);
                        final download = sync?.downloadsToDevice == true;
                        final messenger = ScaffoldMessenger.of(context);
                        void save() => saveStoreSong(context, store, track,
                            onOpenLibrary: widget.onOpenLibrary,
                            offlineLabel: download
                                ? 'دانلود روی دستگاه'
                                : 'ذخیره برای آفلاین',
                            onPrepareOffline: download
                                ? sync!.download
                                : offline == null
                                    ? null
                                    : (copy) async {
                                        final kept = await offline.keep(copy);
                                        if (messenger.mounted) {
                                          messenger.showSnackBar(SnackBar(
                                              content: Text(kept
                                                  ? 'برای پخش بدون اینترنت ذخیره شد.'
                                                  : 'ذخیره برای آفلاین ممکن نشد.')));
                                        }
                                      });
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'افزودن به موسیقی من',
                              onPressed: saving ? null : save,
                              icon: const Icon(RhythmoIcons.plusCircle),
                            ),
                            StoreSongMenu(
                              saving: saving,
                              onSave: save,
                              onReport: () =>
                                  reportStoreSong(context, store, track),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
              if (catalog.status == StoreStatus.loaded && catalog.hasMore)
                SliverToBoxAdapter(
                  child: Center(
                    child: TextButton(
                      onPressed: () => unawaited(catalog.loadMore()),
                      child: const Text('آهنگ‌های بیشتر از گنجینه'),
                    ),
                  ),
                ),
              if (storeSongs.isNotEmpty && widget.onOpenStore != null)
                SliverToBoxAdapter(
                  child: Center(
                    child: TextButton(
                      onPressed: () {
                        _remember();
                        unawaited(widget.store!.search(_query));
                        widget.onOpenStore?.call();
                      },
                      child: const Text('دیدن همه در گنجینه'),
                    ),
                  ),
                ),
            ],
            if (playlists != null) ...[
              if (mine.isNotEmpty || mineState != PlaylistsStatus.loaded)
                _ResultsHeader(title: 'فهرست‌های پخش من', count: mine.length),
              if (mine.isEmpty && mineState != PlaylistsStatus.loaded)
                _GroupStatus(
                  status: mineState,
                  failed: 'فهرست‌های پخش دریافت نشد.',
                  onRetry: playlists.load,
                ),
              SliverList.builder(
                itemCount: mine.length,
                itemBuilder: (context, index) {
                  final playlist = mine[index];
                  return _PlaylistResult(
                    icon: RhythmoIcons.playlist,
                    title: playlist.name,
                    subtitle: [
                      '${persianDigits(playlist.displayTrackCount)} قطعه موسیقی',
                      if (!playlist.isOwner) 'مشترک',
                    ].join(' · '),
                    onTap: () => _openPlaylist(playlist),
                  );
                },
              ),
              if (popular.isNotEmpty || popularState != PlaylistsStatus.loaded)
                _ResultsHeader(
                    title: 'فهرست‌های پخش محبوب', count: popular.length),
              if (popular.isEmpty && popularState != PlaylistsStatus.loaded)
                _GroupStatus(
                  status: popularState,
                  failed: 'فهرست‌های محبوب دریافت نشد.',
                  onRetry: playlists.loadPopular,
                ),
              SliverList.builder(
                itemCount: popular.length,
                itemBuilder: (context, index) {
                  final playlist = popular[index];
                  return _PlaylistResult(
                    icon: RhythmoIcons.fire,
                    title: playlist.name,
                    // Owners stay private: no email, even masked.
                    subtitle: [
                      '${persianDigits(playlist.trackCount)} آهنگ',
                      if (playlist.subscriberCount case final followers?)
                        '${persianDigits(followers)} دنبال‌کننده'
                      else
                        '${persianDigits(playlist.likes.likeCount)} پسند',
                    ].join(' · '),
                    onTap: () => _openPopular(playlist),
                  );
                },
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

/// The searches run before, newest first, while the field is empty.
class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.searches,
    required this.side,
    required this.onRun,
    required this.onRemove,
    required this.onClear,
  });

  final List<String> searches;
  final double side;
  final ValueChanged<String> onRun;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(side, RhythmoSpace.xs, side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
                RhythmoSpace.sm, RhythmoSpace.md, 0, RhythmoSpace.xs),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'جست‌وجوهای اخیر',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onClear,
                  child: const Text('پاک کردن همه'),
                ),
              ],
            ),
          ),
          for (final (index, search) in searches.indexed) ...[
            if (index > 0) const _Hairline(indent: 56),
            ListTile(
              minTileHeight: 52,
              contentPadding: const EdgeInsetsDirectional.only(
                  start: RhythmoSpace.lg, end: 0),
              leading: Icon(RhythmoIcons.clockCounterClockwise,
                  color: theme.colorScheme.onSurfaceVariant),
              title: Text(search, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onRun(search),
              trailing: IconButton(
                tooltip: 'حذف از جست‌وجوهای اخیر',
                onPressed: () => onRemove(search),
                icon: const Icon(RhythmoIcons.x, size: 18),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// «فهرست‌های عمومی»: a rail of 148 px playlist cards (#448).
class _PublicPlaylistRail extends StatelessWidget {
  const _PublicPlaylistRail({
    required this.playlists,
    required this.side,
    required this.onOpen,
  });

  static const double size = 148;

  final List<PublicPlaylist> playlists;
  final double side;
  final ValueChanged<PublicPlaylist> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side, RhythmoSpace.lg, side, 0),
          child: Semantics(
            header: true,
            child: Text('فهرست‌های عمومی', style: theme.textTheme.titleMedium),
          ),
        ),
        const SizedBox(height: RhythmoSpace.sm),
        SizedBox(
          height: size + 52,
          child: ListView.separated(
            key: const ValueKey('search-public'),
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: side),
            itemCount: playlists.length,
            separatorBuilder: (_, __) => const SizedBox(width: RhythmoSpace.md),
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              final likes = playlist.likes.likeCount;
              return SizedBox(
                width: size,
                child: InkWell(
                  borderRadius: RhythmoRadii.control,
                  onTap: () => onOpen(playlist),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RhythmoArtworkTile(
                          seed: playlist.shareToken,
                          icon: RhythmoIcons.playlist,
                          size: size),
                      const SizedBox(height: RhythmoSpace.xs),
                      Text(playlist.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall),
                      Text(
                        [
                          '${persianDigits(playlist.trackCount)} آهنگ',
                          // Followers, as the design asks, where the server
                          // counts them; likes otherwise.
                          if (playlist.subscriberCount case final followers?)
                            '${persianDigits(followers)} دنبال‌کننده'
                          else if (likes > 0)
                            '${persianDigits(likes)} پسند',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// A faint line between rows, inset from the start so it begins where the
/// text does and leaves the artwork column clear.
class _Hairline extends StatelessWidget {
  const _Hairline({required this.indent});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        indent: indent,
        endIndent: RhythmoSpace.lg,
        color: Theme.of(context).colorScheme.outlineVariant.withValues(
              alpha: 0.45,
            ),
      );
}

/// The hairline between track rows: from the title's start edge.
/// The space between two track rows. Rows are told apart by their artwork
/// and spacing, not by lines, which made long lists read as busy.
class _RowHairline extends StatelessWidget {
  const _RowHairline();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 2);
}

/// A group's title in the search results, with how many it found.
class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader(
      {required this.title, required this.count, this.onShuffle});

  final String title;
  final int count;

  /// Plays these results shuffled; null offers no shuffle.
  final VoidCallback? onShuffle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 20, 8, 6),
        child: Semantics(
          header: true,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (count > 0)
                Text(
                  persianDigits(count),
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              if (onShuffle case final shuffle?) ...[
                const SizedBox(width: RhythmoSpace.xs),
                // A phone has no room for the label beside the count.
                if (MediaQuery.sizeOf(context).width < 480)
                  IconButton(
                    tooltip: 'پخش تصادفی نتایج',
                    onPressed: shuffle,
                    icon: const Icon(RhythmoIcons.shuffle),
                  )
                else
                  TextButton.icon(
                    onPressed: shuffle,
                    icon: const Icon(RhythmoIcons.shuffle, size: 18),
                    label: const Text('پخش تصادفی نتایج'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A group still loading, or failed, in the search results.
class _GroupStatus extends StatelessWidget {
  const _GroupStatus({
    required this.status,
    required this.failed,
    required this.onRetry,
  });

  final PlaylistsStatus status;
  final String failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 0, 4),
        child: status == PlaylistsStatus.error
            ? Row(
                children: [
                  Icon(RhythmoIcons.warningCircle,
                      size: 20, color: colors.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(failed)),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('تلاش دوباره'),
                  ),
                ],
              )
            : const SizedBox(
                height: 48,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: 'در حال دریافت',
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// A playlist found by the search.
class _PlaylistResult extends StatelessWidget {
  const _PlaylistResult({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      onTap: onTap,
      minTileHeight: 64,
      minVerticalPadding: 6,
      contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 8),
      horizontalTitleGap: 12,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(RhythmoRadii.sm),
        ),
        child: Icon(icon, color: colors.onSecondaryContainer),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style:
            theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall
            ?.copyWith(color: colors.onSurfaceVariant, height: 1.3),
      ),
      trailing: Icon(RhythmoIcons.caretLeft, color: colors.onSurfaceVariant),
    );
  }
}

/// A library tab whose label is always shown in full.
class _TabLabel extends StatelessWidget {
  const _TabLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Tab(
        // A full touch target, a little taller than Material's default.
        height: 48,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, softWrap: false),
        ),
      );
}

/// Keep Scaffold's vertical safe-area/player clearance, but share the
/// scrolling content's horizontal gutter instead of the viewport edge.
class _LibraryAddButtonLocation extends FloatingActionButtonLocation {
  const _LibraryAddButtonLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final offset =
        FloatingActionButtonLocation.endFloat.getOffset(scaffoldGeometry);
    final width = scaffoldGeometry.scaffoldSize.width;
    final gutter =
        width >= 900 ? ((width - 880) / 2).clamp(40.0, 10000.0) : 16.0;
    final shift = gutter - 16;
    return offset.translate(
      scaffoldGeometry.textDirection == TextDirection.rtl ? shift : -shift,
      0,
    );
  }
}

/// On the web a trackpad or shift-wheel horizontal scroll must not switch
/// library tabs; there the tab bar is the only way across. Phones keep the
/// swipe.
@visibleForTesting
ScrollPhysics? libraryTabViewPhysics({bool isWeb = kIsWeb}) =>
    isWeb ? const NeverScrollableScrollPhysics() : null;
