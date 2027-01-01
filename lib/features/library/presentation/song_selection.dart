import 'package:flutter/material.dart';
import 'package:rhythmo/core/design/design.dart';
import 'package:rhythmo/core/persian_digits.dart';
import 'package:rhythmo/core/widgets/rhythmo_icons.dart';
import 'package:rhythmo/features/library/presentation/rhythmo_dock.dart';
import 'package:rhythmo/features/player/application/player_controller.dart';
import 'package:rhythmo/features/player/presentation/mini_player.dart';

/// Something to do with the selected songs. Without [onPressed] it is shown
/// but unavailable, so the buttons keep their places.
class SongSelectionAction {
  const SongSelectionAction(this.icon, this.label, this.onPressed,
      {this.destructive = false});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool destructive;
}

/// The list whose songs are being selected.
abstract interface class SongSelectionHost {
  int get selectedCount;
  bool get allSelected;
  void clearSelection();
  void toggleSelectAll();

  /// The labelled buttons at the bottom of the screen.
  List<SongSelectionAction> get mainActions;

  /// The rest, under «بیشتر».
  List<SongSelectionAction> get moreActions;
}

/// Lets a song list hand its selection to the screen around it, whose header
/// and dock give way to [SongSelectionHeader] and [SongSelectionBar]. They
/// take the same space, so the list never moves under the finger.
class SongSelectionController extends ChangeNotifier {
  SongSelectionHost? _host;
  bool _disposed = false;

  SongSelectionHost? get host => _host;
  bool get active => _host != null;

  /// [host] says that its selection changed.
  void update(SongSelectionHost host) {
    if (host.selectedCount > 0) {
      _host = host;
    } else if (identical(_host, host)) {
      _host = null;
    } else {
      return;
    }
    notifyListeners();
  }

  /// [host] is gone, and its selection with it.
  void detach(SongSelectionHost host) {
    if (_disposed || !identical(_host, host)) return;
    _host = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void clear() => _host?.clearSelection();
}

/// How many songs are selected, with cancel and select all.
class SongSelectionHeader extends StatelessWidget {
  const SongSelectionHeader({super.key, required this.host});

  final SongSelectionHost host;

  @override
  Widget build(BuildContext context) {
    final all = host.allSelected;
    return Row(
      children: [
        IconButton(
          tooltip: 'لغو انتخاب',
          onPressed: host.clearSelection,
          icon: const Icon(RhythmoIcons.x),
        ),
        const SizedBox(width: RhythmoSpace.sm),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Text(
              '${persianDigits(host.selectedCount)} آهنگ انتخاب شد',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        TextButton(
          onPressed: host.toggleSelectAll,
          child: Text(all ? 'لغو همه' : 'انتخاب همه'),
        ),
      ],
    );
  }
}

/// The dock while songs are selected: the mini player stays, and labelled
/// actions take the place of the destinations, in reach of the thumb.
class SongSelectionBar extends StatelessWidget {
  const SongSelectionBar({super.key, required this.player, required this.host});

  final PlayerController player;
  final SongSelectionHost host;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final more = host.moreActions;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaQuery.removePadding(
          context: context,
          removeBottom: true,
          child: MiniPlayer(player: player),
        ),
        Material(
          color: theme.brightness == Brightness.dark
              ? RhythmoColors.surfaceStrong
              : colors.surfaceContainerHigh,
          child: SafeArea(
            top: false,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    maxWidth: dockNavWidth, minHeight: dockNavHeight),
                child: Row(
                  children: [
                    for (final action in host.mainActions)
                      Expanded(
                        child: Semantics(
                          button: true,
                          enabled: action.onPressed != null,
                          child: InkWell(
                            onTap: action.onPressed,
                            child: _BarItem(action.icon, action.label,
                                enabled: action.onPressed != null),
                          ),
                        ),
                      ),
                    if (more.isNotEmpty)
                      Expanded(
                        child: PopupMenuButton<VoidCallback>(
                          tooltip: 'اقدامات انتخاب‌شده‌ها',
                          onSelected: (action) => action(),
                          itemBuilder: (_) => [
                            for (final action in more)
                              PopupMenuItem(
                                value: action.onPressed,
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: Icon(action.icon,
                                      color: action.destructive
                                          ? colors.error
                                          : null),
                                  title: Text(
                                    action.label,
                                    style: action.destructive
                                        ? TextStyle(color: colors.error)
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                          child: const _BarItem(
                              RhythmoIcons.dotsThreeVertical, 'بیشتر'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem(this.icon, this.label, {this.enabled = true});

  final IconData icon;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        theme.colorScheme.onSurface.withValues(alpha: enabled ? 1 : 0.38);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: dockNavHeight),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: color),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// List controls that wait while songs are selected: they keep their place,
/// faded and out of reach.
class SongSelectionPause extends StatelessWidget {
  const SongSelectionPause(
      {super.key, required this.paused, required this.child});

  final bool paused;
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        excluding: paused,
        child: ExcludeFocus(
          excluding: paused,
          child: IgnorePointer(
            ignoring: paused,
            child: Opacity(opacity: paused ? 0.38 : 1, child: child),
          ),
        ),
      );
}

/// The violet check over a selected song's cover.
class SongSelectedMark extends StatelessWidget {
  const SongSelectedMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Icon(RhythmoIcons.check, size: 26, color: colors.onSecondary),
    );
  }
}
