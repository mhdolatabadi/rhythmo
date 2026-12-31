import 'package:rhythmo/features/library/data/track_artwork.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rhythmo/core/design/design.dart';
import 'package:rhythmo/core/persian_digits.dart';
import 'package:rhythmo/core/widgets/rhythmo_icons.dart';
import 'package:rhythmo/features/library/data/track.dart';
import 'package:rhythmo/features/player/application/player_controller.dart';
import 'package:rhythmo/features/player/presentation/now_playing_screen.dart';

/// The same compact now-playing bar on Android and the web.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.player, this.showVolume});

  final PlayerController player;

  /// Volume remains available on wide browsers and can be overridden.
  final bool? showVolume;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: player,
        builder: (context, _) {
          final track = player.track;
          if (track == null) return const SizedBox.shrink();

          final status = player.status;
          final duration = player.duration?.inMilliseconds ?? 0;
          final progress = duration > 0
              ? (player.position.inMilliseconds / duration)
                  .clamp(0.0, 1.0)
                  .toDouble()
              : null;
          // Give the footer its own surface so artwork, controls and ink
          // effects travel together when another route opens.
          return Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) => _CompactMiniPlayer(
                      track: track,
                      status: status,
                      player: player,
                      busy: status == PlayerStatus.loading ||
                          status == PlayerStatus.buffering,
                      playing: status == PlayerStatus.playing ||
                          status == PlayerStatus.buffering,
                      progress: progress,
                      showVolume:
                          constraints.maxWidth >= 620 && (showVolume ?? kIsWeb),
                      onOpen: () => openNowPlaying(context, player),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _CompactMiniPlayer extends StatelessWidget {
  const _CompactMiniPlayer({
    required this.track,
    required this.status,
    required this.player,
    required this.busy,
    required this.playing,
    required this.progress,
    required this.showVolume,
    required this.onOpen,
  });

  final Track track;
  final PlayerStatus status;
  final PlayerController player;
  final bool busy;
  final bool playing;
  final double? progress;
  final bool showVolume;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 4, 4),
          child: Row(
            children: [
              InkWell(
                borderRadius: RhythmoRadii.control,
                onTap: onOpen,
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: _MiniArtwork(track: track, status: status, size: 42),
                  ),
                ),
              ),
              const SizedBox(width: RhythmoSpace.sm),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(RhythmoRadii.sm),
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _MiniTrackText(
                      track: track,
                      status: status,
                      needsTap: player.needsTap,
                    ),
                  ),
                ),
              ),
              if (showVolume) VolumeControl(player: player),
              // Skipping and seeking are available on the now-playing screen.
              if (busy)
                const SizedBox.square(
                  dimension: 48,
                  child: Padding(
                    padding: EdgeInsets.all(13),
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else
                IconButton(
                  tooltip: status == PlayerStatus.error
                      ? 'تلاش دوباره'
                      : playing
                          ? 'توقف'
                          : 'پخش',
                  onPressed: player.toggle,
                  icon: Icon(
                    status == PlayerStatus.error
                        ? RhythmoIcons.arrowsClockwise
                        : playing
                            ? RhythmoIcons.pauseFill
                            : RhythmoIcons.playFill,
                    color: colors.onSurface,
                  ),
                ),
            ],
          ),
        ),
        // A thin coral line along the top edge shows how far the song is.
        if (progress case final value?)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            // Playback time runs left to right, as on every media control.
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: LinearProgressIndicator(
                value: value,
                minHeight: 2,
                color: colors.primary,
                backgroundColor: RhythmoColors.transparent,
              ),
            ),
          ),
      ],
    );
  }
}

class _MiniArtwork extends StatelessWidget {
  const _MiniArtwork({
    required this.track,
    required this.status,
    required this.size,
  });

  final Track track;
  final PlayerStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = status == PlayerStatus.error
        ? RhythmoIcons.warningCircle
        : track.isLocal
            ? RhythmoIcons.deviceMobile
            : null;
    final radius = size >= 44 ? RhythmoRadii.sm : RhythmoRadii.xs;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: artworkTint(track.id),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: TrackCover(
          track: track,
          radius: radius,
          child: icon == null
              ? RhythmoCoverRhythm(seed: track.id, size: size * 0.42)
              : Icon(
                  icon,
                  size: size * 0.36,
                  color: RhythmoColors.onSurfaceVariant,
                )),
    );
  }
}

class _MiniTrackText extends StatelessWidget {
  const _MiniTrackText({
    required this.track,
    required this.status,
    this.needsTap = false,
  });

  final Track track;
  final PlayerStatus status;

  /// The browser wants a tap before it plays audio.
  final bool needsTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      // The mini player is the scaffold's bottom bar, which may be as tall
      // as the screen; a Column that took all of it covered the library.
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          switch (status) {
            PlayerStatus.error => playbackErrorShort,
            PlayerStatus.loading ||
            PlayerStatus.buffering =>
              'در حال بارگذاری…',
            _ when needsTap => 'برای پخش، دکمهٔ پخش را بزن.',
            _ => trackSubtitle(track),
          },
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: status == PlayerStatus.error
                    ? colors.error
                    : colors.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

/// Mute and a short volume slider for the desktop bar (#381). The volume is
/// the listener's own, kept between sessions, under the system volume.
class VolumeControl extends StatelessWidget {
  const VolumeControl({super.key, required this.player});

  final PlayerController player;

  @override
  Widget build(BuildContext context) {
    final level = player.muted ? 0.0 : player.volume;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: player.muted ? 'صدا' : 'بی‌صدا',
            onPressed: player.toggleMute,
            icon: Icon(
              level == 0
                  ? RhythmoIcons.speakerX
                  : level < 0.5
                      ? RhythmoIcons.speakerLow
                      : RhythmoIcons.speakerHigh,
            ),
          ),
          SizedBox(
            width: 112,
            // A Slider otherwise takes the scaffold footer's maximum height.
            height: 48,
            child: Slider(
              value: level,
              semanticFormatterCallback: (value) =>
                  persianDigits('${(value * 100).round()}٪'),
              onChanged: player.setVolume,
            ),
          ),
        ],
      ),
    );
  }
}
