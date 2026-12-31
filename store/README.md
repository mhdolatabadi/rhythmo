# Store listing assets

Ready-to-upload graphics for Cafe Bazaar (and Google Play), made from the real app (#204).

| File | Size | Use |
|---|---|---|
| `listing/screenshot-1.png` … `screenshot-7.png` | 1080×1920 | Phone screenshots, in this order |
| `listing/rhythmo-teaser-1920x1080.mp4` | 1920×1080, 24 s, H.264 + AAC | Teaser video |
| `listing/feature-graphic-1024x500.png` | 1024×500 | Header / feature graphic |
| `listing/icon-512.png` | 512×512 | High-resolution icon |
| `../server/internal/httpapi/public/social.png` | 1200×630 | The public site's link preview, from `tools/social.html` |

The screenshots come from the Flutter app rendered with seeded data in a
widget fixture. Real device controls and browser-specific behavior require
separate checks. The teaser's background audio is generated.

## Regenerating

Do this after UI changes. You need Flutter, node with Playwright, Chromium and an ffmpeg with libx264 on `PATH`. Use `NODE_PATH` when Playwright is installed globally and `CHROME_PATH` to select a system Chromium. Set `RHYTHMO_ASSET_ORIGIN` to a local static server rooted at the repository if the browser blocks `file:` URLs. No backend, database or real account is involved: the app runs against the test fakes with a seeded, made-up library.

1. Render the raw app screens (a 412×915 phone at 2.625×, into `tools/raw/`) and the README's desktop shots (1440×900, into `docs/screenshots/`):

   ```sh
   flutter test test/screenshots/app_screenshots_test.dart --dart-define=SCREENSHOTS=true
   ```

   `--dart-define=SIZE=phone`, `SIZE=desktop` or `SIZE=review` renders one
   set. Review captures for settings, admin, search actions and discovery
   playback go to `docs/screenshots/review/`.
2. Frame the screenshots and draw the graphics: `node store/tools/frames.js && node store/tools/misc.js`.
3. Render and encode the teaser (about 24 s): `store/tools/encode.sh`.

Generate `listing/icon-512.png` with `python3 tool/generate_icons.py`.
The generator is also the source of the Android launcher, PWA and site icons.

Headlines and captions live in `tools/frames.js` (screenshots) and `tools/teaser.html` (video).
