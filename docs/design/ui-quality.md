# UI, UX and frontend quality review

This review covers the Flutter app on Web and Android and the server-rendered
public site. The visual reference is [DESIGN.md](../../DESIGN.md), the current
tokens and the real screens rendered with synthetic data. Pixel alignment is
checked against shared gutters, widths and control bounds. There is no external
pixel-perfect reference for every screen.

## Screen and component inventory

| Family | What was reviewed | Evidence and remaining coverage |
| --- | --- | --- |
| App shell and account access | Header, dock, guest entry, sign-in, signup and reset codes, verification, session restore and offline notice | Guest entry and sign-in rendered. Other form, keyboard and error variants reviewed in code and existing widget tests. Verify virtual keyboard and system insets again in the Android build. |
| Discovery, library and search | Home, tracks, new on device, artists/albums, liked songs, search and recent searches, action and selection menus | Library, home, liked empty state, search actions and discovery while playing rendered. Shared row actions have a widget regression. Large collections, selection with text scaling and offline recovery are follow-up scenarios. |
| Collection, playlists and recommendations | Ganjineh listing, search and artist/album details, popular/personal/shared playlists, recommendations and playlist actions | Collection, guest popular and library playlist scenarios rendered. Review playback with a real device and guest/session transitions separately. |
| Player and audio tools | Mini player, now playing, queue, cover, volume, lyrics, sleep timer, equalizer, audio identification, device share/download | Mini player and now playing rendered. Footer integration and desktop volume have geometry tests. Media decoding, permission prompts, output routes and the Android chooser require platform testing. |
| Settings and device | Account/profile entry, storage, playback, queue, appearance, tab editor, device permissions, bots, about, support and account deletion | Settings rendered at phone and desktop sizes. The shared group has alignment tests. Review subpage sizing and text scale. |
| Admin and social | Admin landing, account lookup, reviews/reports, quota and archive, public profile editing, activity and notifications | Admin landing and publication queue rendered with fake data. Public profile rendered in Chromium. Protected moderation, report confirmation, activity and permission variants have source/test coverage, without production account data. |
| Public site | Landing, shared playlist, collection, song, artists, albums, profile, privacy, deletion and missing page | Real Go handlers rendered at 360 and 1280 CSS px with local fonts and logo. The checks cover horizontal overflow, width limit, selected 48 px targets and initial keyboard focus. |

The screenshot suite renders 29 cases, including eighteen dedicated review
images. It uses Flutter's test renderer. Native OS UI, browser-only branches,
accessibility devices, dark/light combinations and every data state are not
implied by a passing screenshot test.

## Findings and follow-ups

| Priority | Finding | Evidence and next check |
| --- | --- | --- |
| High | Playback position updates reach library row builders and other playback listeners | Every engine position calls `notifyListeners` in [PlayerController](../../lib/features/player/application/player_controller.dart). The [library row sliver](../../lib/features/library/presentation/library_screen.dart) listens to that controller, although row state needs track selection and status. Profile playback while scrolling a long list, then separate progress listeners from the row-state listener and compare rebuild counts and frame times. |
| High | Admin detail pages still vary in desktop width and grouping | [Admin landing](../../lib/features/admin/presentation/admin_screen.dart) uses a centered width cap. [Storage requests](../../lib/features/admin/presentation/storage_requests_screen.dart) uses a full-width list. Bring the moderation queues and reports onto a common page shell and check them at 320 and 1440 px, including loading and permission errors. |
| Medium | Very long public song titles can push playback controls below the first screen | The public song fixture uses an unbroken long title and the mobile render shows the title taking most of the first viewport. Keep the title accessible while placing the primary listening action within reach. Test normal and stress cases and recheck keyboard focus. |
| Medium | Cover data is bounded on fetch, while decode sizes do not follow the display size | [TrackCover](../../lib/features/library/data/track_artwork.dart) passes the original bytes to `Image.memory`. Measure memory and decode time with realistic covers, then check whether sizing decodes to the consumer's pixel size reduces work without softening large artwork. |
| Medium | Secondary app routes use a mix of raw and shared spacing/shell components | [Settings](../../lib/features/settings/presentation/settings_screen.dart) centralizes its gutter, while the [tab editor](../../lib/features/settings/presentation/appearance_settings_section.dart) lays its rows out directly in a full-width reorderable list. Apply the same content cap to secondary settings and check RTL with a 200% text scale. |
| Medium | Translucent effects are a profiling target on lower-end devices | The [glass component](../../lib/core/widgets/glass_surface.dart) uses a backdrop filter for blur variants, including some editor/upload surfaces. Capture raster timings on Android before changing the visual effect. |

These priorities reflect impact and confidence. Source findings about frame
work or memory are hypotheses about performance impact until measured.

## Recurring review

1. Open a PR with the affected route, shared component and data states. Compare
   phone and desktop evidence before and after the change. Check long Persian
   and Latin text, RTL, keyboard/focus, touch size, safe area and accessibility
   text scale where relevant.
2. Run the [app capture fixture](../../test/screenshots/app_screenshots_test.dart)
   and the public design check. Review the CI artifacts side by side and
   commit updated references under [screenshots](../screenshots/) for changed
   screens. When a user-visible flow changes, add a state or interaction test
   that would catch the reported problem.
3. For frontend performance changes, compare a release web build or Android
   profile build in the same environment. Record browser/device, viewport,
   cache/network state and repetitions. For startup measure initial resource
   bytes and time to the first usable screen. For scroll/playback measure
   build and raster frames with the same library and artwork. A debug widget
   test is useful for geometry, and a profile trace is needed for frame costs.
4. Regenerate the shared logo outputs with the [generator](../../tool/generate_icons.py),
   then compare the small favicon/notification mark and larger launcher/store
   versions. Refresh the [store assets](../../store/listing/) with synthetic data.

## Release web baseline

Measured on synthetic guest startup using Flutter 3.47.9 release JavaScript
output, Chromium 156 headless on an AMD EPYC 9V74 cloud host, a local
uncompressed HTTP server, mocked API and fresh browser context per run.
Three runs per viewport, height 900 CSS px. The metric is Flutter's first
frame event. Account data, actual network latency and device GPU costs are
outside this measurement.

| Width | Median first frame | First frame range | Largest startup long task observed |
| --- | ---: | ---: | ---: |
| 360 px | 1,320 ms | 1,150–1,386 ms | 481 ms |
| 1,440 px | 1,201 ms | 1,077–1,236 ms | 604 ms |

The browser requested about 10.98 MB of same-origin resources before the
first frame in each run, as measured by Resource Timing body sizes. The
local server sent these assets uncompressed. The result flags startup JS
and CanvasKit as the first performance investigation. Compare cold and warm
startup on a constrained browser or device before interpreting absolute
milliseconds as a release target. A second run while analysis and visual jobs were
active produced medians of 1,713 and 1,987 ms with the same resource body sizes.

| Release asset | Raw bytes | Gzip bytes |
| --- | ---: | ---: |
| App JavaScript | 4,860,522 | 1,338,736 |
| Flutter bootstrap | 14,665 | 5,797 |
| Chromium CanvasKit | 5,428,806 | 2,059,127 |
| Generic CanvasKit | 7,284,602 | 2,911,112 |

Chromium and generic CanvasKit are alternative variants. CI checks the
per-file compressed sizes with `python3 tool/check_web_budget.py` after the
release build. A change to the cap needs a same-build baseline and reason in
the PR. This budget does not stand in for cache, responsiveness or frame
timing tests.

To repeat the browser measure, build with the release CI flags, including
`--base-href /app/` and `--dart-define=API_BASE_URL=https://music.example.com`.
Serve `build/web` at a local `/app/` URL. Match the production Nginx mapping
from `/app/canvaskit-<engineRevision>/` to `build/web/canvaskit/`, or use a
symlink inside the local build output. Run
`CHROME_PATH=/path/to/chromium node tool/profile_web_startup.cjs http://127.0.0.1:37375/app/`
with Playwright available on `NODE_PATH`. Record any hardware or network
changes before comparing times.

## Audit follow-up

- Secondary tab settings and the storage and profile report screens use a
  centered viewport. Song reports use the same content cap as the admin
  landing and publication review. Review images include the tab editor and
  refreshed publication queue.
- Public song pages place the audio control before the full title. The
  long-title browser fixture checks that the player is above 480 CSS px at
  both supported test widths.
- Library rows and artist/album lists subscribe to track identity changes.
  The controller test sends ten position events and observes no row-state
  notifications during those events. Progress controls still use playback
  updates.
- Cover widgets request a native decode sized to their layout and device
  pixel ratio. The regression checks a 48 px cover at 2× and preserves the
  fallback. Real-device frame and peak-memory measurements remain open.
- Web code for the admin screen loads on first use. The main release script
  changed from 4,860,522 to 4,814,183 raw bytes and from 1,338,736 to
  1,330,692 gzip bytes. The bootstrap grew by 53 gzip bytes, so their
  combined startup cost fell by 7,991 gzip bytes. CanvasKit sizes are
  unchanged. This measures payload, not a guaranteed startup time gain.
