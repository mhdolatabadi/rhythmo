---
name: rhythmo
description: A private music locker in dark glass, Persian and right to left.
colors:
  night: "#070810"
  surface: "#121522"
  surface-strong: "#191D2D"
  surface-raised: "#23283A"
  ember: "#FF626A"
  on-ember: "#250005"
  ember-container: "#462026"
  on-ember-container: "#FFDADB"
  violet: "#8D7CFF"
  violet-container: "#2A2454"
  on-violet-container: "#E5DFFF"
  text: "#F5F1F7"
  text-muted: "#A9A1AE"
  outline: "#8B8290"
  outline-quiet: "#3C3743"
  glass-border: "#FFFFFF33"
  glass-border-soft: "#FFFFFF1F"
typography:
  display:
    fontFamily: "Vazirmatn"
    fontSize: "24px"
    fontWeight: 500
    lineHeight: 1.35
  headline:
    fontFamily: "Vazirmatn"
    fontSize: "20px"
    fontWeight: 500
    lineHeight: 1.4
  title:
    fontFamily: "Vazirmatn"
    fontSize: "15px"
    fontWeight: 500
    lineHeight: 1.45
  body:
    fontFamily: "Vazirmatn"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.6
  label:
    fontFamily: "Vazirmatn"
    fontSize: "13px"
    fontWeight: 500
    lineHeight: 1.4
rounded:
  xs: "8px"
  sm: "12px"
  md: "14px"
  lg: "18px"
  xl: "24px"
  sheet: "28px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "20px"
  xxl: "24px"
  xxxl: "32px"
  huge: "48px"
components:
  button-primary:
    backgroundColor: "{colors.ember}"
    textColor: "{colors.on-ember}"
    rounded: "{rounded.md}"
    padding: "10px 16px"
    height: "48px"
  button-tonal:
    backgroundColor: "{colors.violet-container}"
    textColor: "{colors.on-violet-container}"
    rounded: "{rounded.md}"
    height: "48px"
  icon-button:
    rounded: "{rounded.pill}"
    size: "48px"
  card:
    backgroundColor: "{colors.surface}"
    rounded: "{rounded.lg}"
  sheet:
    backgroundColor: "{colors.surface-strong}"
    rounded: "{rounded.sheet}"
  track-row:
    height: "56px"
    rounded: "{rounded.md}"
---

# Design System: rhythmo

The source of truth is `lib/core/design/tokens.dart`; this file explains
how to use it. The debug-only gallery (Settings → «سامانهٔ طراحی») shows
every token and component, and `test/design_system_test.dart` keeps the code
honest (see *Do's and Don'ts*).

## Visual identity assets

Use this page as the entry point for the current identity. The repo keeps the
source artwork and screenshots next to the code that renders them.

| Asset | Source and current output |
| --- | --- |
| App icon (launcher, stores, share cards) | [Icon generator](tool/generate_icons.py), [canonical bar-play PNG](assets/icon/rhythmo.png), [Android launcher resources](android/app/src/main/res/) and the [share-card copy](server/internal/ogimage/rhythmo.png) |
| Small mark (headers, sign-in, browser tab) | The same four bars, 15% larger in their tile: [app](assets/icon/rhythmo-mark.png), [public site](server/internal/httpapi/public/rhythmo.png) and [favicon](web/icons/favicon.svg) |
| Installed web app | [Web icons](web/icons/), generated from the same artwork |
| Link preview of the site | [social.png](server/internal/httpapi/public/social.png), drawn from [social.html](store/tools/social.html) by `store/tools/misc.js` |
| Type, colors, spacing and controls | [Flutter design tokens](lib/core/design/tokens.dart) and the component guidance below |
| App screenshots | [Desktop reference screenshots](docs/screenshots/) and the [screenshot fixture](test/screenshots/app_screenshots_test.dart) |
| Android store listing | [Phone screenshots, graphics and teaser](store/listing/) and their [generation instructions](store/README.md) |

**The mark.** Four sound bars, each shorter than the last, form a play button
pointing right in both writing directions. Three bars are ember and the last
is violet; in one colour (themed icons, notifications) all four match. It is
always flat: no gradient, gloss or shadow inside the tile.

Keep the identity up to date as part of the change that affects it:

- For a logo change, edit the generator, run `python3 tool/generate_icons.py`,
  then `node store/tools/misc.js` for the graphics that carry the logo, and
  review the Flutter asset, Android launcher, PWA, public-site and share-card
  versions together. Never place a logo file by hand.
- Use the small mark up to 56px and the full icon above that.
- For a visible layout or interaction change, rerun the screenshot fixture
  and review the affected phone and desktop views in Persian RTL. Replace
  the affected reference screenshots and refresh the storefront exports
  when their published screens have changed.
- For changes to colors, typography or spacing, update the design tokens and
  the matching entries here. If an asset lives at a new path, update this
  table in the same PR.
- Use the existing synthetic screenshot library. Check that artwork and
  text stay legible in the narrowest view and that no personal track or
  account information appears in the exports.

The [UI quality review](docs/design/ui-quality.md) keeps the route inventory,
responsive evidence and release web baseline together. The
[phone and desktop review images](docs/screenshots/review/) include settings,
administration, search actions and discovery with an active player.

## Overview

**Creative North Star: "Listening at night"** *(proposed, to be confirmed by
the owner)*

rhythmo is a dark room with music playing. The canvas is near-black
navy night, with a still and very faint trace of two lights: ember red in the
top corner and a cool violet on the opposite side. These
are the only two brand colours; a screen is never tinted by the playing
track (a cover without art still gets its own quiet tile colour). Surfaces
are frosted glass: translucent, softly bordered, and blurred only where a
layer truly floats over content. The interface is an
*Operate* surface: scanning a library, finding a song and controlling
playback outrank decoration, and the layout is compact: small covers, tight
rows, bold but modest titles. Its personality lives in precise details: the
still aurora and the small equalizer beside the playing track, the only
thing that moves on its own.

**Key Characteristics:**
- Dark first. The dark glass theme is the brand and the default. A light
  theme (Settings → appearance, from #281) uses Material's scheme seeded
  from a deeper ember (`RhythmoColors.lightSeed`): its containers are plain
  tonal fills, not translucent glass, and its focus ring is that ember.
  Primary buttons use the same ember (#C22D3B) and selection a deeper violet
  (#5B47C7).
- One accent at a time. Ember marks the primary action and the playing
  state; violet marks selection and secondary emphasis.
- Glass with restraint. Blur is reserved for chrome and panels; cards and
  rows stay flat.
- Persian first: right to left, Vazirmatn throughout, and generous line
  heights for diacritics.

## Colors

A near-black night with one warm and one cool light.

### Primary
- **Ember** (#FF626A): the primary button, the add button, the playing
  line in lyrics, focus rings and the active tab. Text on it is
  **On-ember** (#250005).
- **White** (Text on night) marks what is on or playing: every play
  button (`rhythmoPlayStyle` in the app, `.button.play` and
  `.icon-button.play` on the public site), the dock's selected icon, switches that
  are on and slider tracks. Text buttons are plain text colour, not
  ember.
- **Artwork tints** (`artworkTint`): tiles standing in for missing cover
  art take dark hues between violet and ember only, never green or blue. A
  song shows five sound bars on its tint (`RhythmoCoverRhythm`), with heights
  from the song's id, so a library without covers still has variety. Bars
  and icons on a tint keep the dark theme's muted colour in both themes. A
  tile that is not a song shows an icon.
- **Ember Container** (#462026) with **On-ember Container** (#FFDADB): the
  playing track's artwork tile and other "now" highlights.

### Secondary
- **Violet** (#8D7CFF) and **Violet Container** (#2A2454) with
  **On-violet Container** (#E5DFFF): selected chips, toggles that are on
  (shuffle, repeat), empty-state badges.

### Neutral
- **Night** (#070810): the canvas, from which the ambient gradient
  (#11142A → #0A0C18 → night) rises. On it sit two blurred glows, ember
  (6%) at the top end corner and violet (8%) on the start side, fading
  into night at the bottom (`RhythmoBackdrop`). It stays navy and never
  moves. The web splash and the Android start window use plain night.
- **Surface / Surface Strong / Surface Raised** (#121522, #191D2D,
  #23283A): glass bases, sheets and the highest container.
- **Text** (#F5F1F7) and **Text Muted** (#A9A1AE): both meet 4.5:1 on every
  surface (muted is 8:1 on night, 5.9:1 on Surface Raised). Muted carries
  every secondary line, so the main line reads first.
- **Outline** (#8B8290) for control borders (3:1). **Outline Quiet**
  (#3C3743) for dividers.
- **Glass Border** (white at 20%) and **Glass Border Soft** (white at 12%).

### Named Rules
**The One Light Rule.** A screen has one bright filled control at a time:
the action that matters most. Where music plays that is the white play
button; elsewhere it is ember. The public site's header buttons are outlined
for this reason. Everything else is white-on-state, tonal,
outlined or text.

**The No-Grey-On-Colour Rule.** Text on a tint or container uses that
container's own "on" colour, never a generic grey.

## Typography

**Font:** Vazirmatn (bundled, weights 400, 500 and 700), with Latin and
digits in the same family. Persian digits come from `persianDigits()`.

**Character:** Calm. Six sizes and three weights. Hierarchy comes first from
colour (text vs. muted), then from size, and only last from weight. Nothing
on a screen is heavier than it needs to be.

### Hierarchy
- **Display** (500, 24px, 1.35): rare. The library's large collapsing title.
- **Headline** (500, 20px; headlineSmall 18px): the now-playing title and
  dialog titles. Big enough, never bold.
- **Title** (500, 15px; titleSmall 13px): sheet titles. Section labels use
  titleSmall in Text Muted: quiet signposts, not headings.
- **Body** (400, 15/13/12px, 1.5–1.6): list rows use bodyLarge for the main
  line and bodyMedium in Text Muted for the second. Lines stay within 65–75
  characters (`RhythmoSpace.readingWidth`).
- **Label** (500, 13/12/11px): buttons, chips, times. Times use tabular
  figures.

### Named Rules
**The Quiet Weight Rule.** Bold (700) is for buttons, the playing line in
lyrics and nothing else. A row that is playing goes to 500, not bold.

**The Two Tones Rule.** A row has at most two lines: the name in Text, the
detail in Text Muted at a smaller size. Never a third colour, never two
bold lines.

**The No Divider Rule.** Rows in a list are separated by space and artwork,
not by lines.

**The Diacritic Room Rule.** Persian body text never goes below a 1.5 line
height; Arabic-script marks must not collide.

### Spelling
The copy uses one form of each word: «جست‌وجو», never «جستجو», and the hamza
form of the ezafe, «همهٔ آهنگ‌ها», never «همه‌ی آهنگ‌ها».
`test/persian_copy_test.dart` checks both.

## Layout

- **Phones** (from 360px): a 16px gutter, and 24px for sheet and section
  headings. Floating chrome (the mini player, FABs) reserves its own space:
  lists end with the bottom system inset (`rhythmoListBottomPadding`) plus
  the chrome's height, so the last row is never covered.
- **Desktop:** content is centred and capped at 960px
  (`RhythmoSpace.pageWidth`). Lists of settings rows are capped at 720px
  (`listWidth`), and reading columns such as now playing and identify at
  520px. Nothing touches the window edges.
- **Spacing rhythm:** 4/8/12/16/20/24/32/48. The app is compact: use tight
  steps (4–8) inside a group and 12–16 between groups, with more space
  above a heading than below it. 24 and up are rare.
- **Song actions:** Show a trailing three-dot menu on song rows and a
  three-dot overlay on song shelves. Use at least a 48 px target and label the
  control for keyboard and assistive technology. Show actions supported by the
  track's source and the current user's permissions. Use `SongRowMenu` for
  shared playback, details and personal audio sharing. Keep a dark circular
  backing behind the white dots over artwork. Enqueue silently until explicit
  playback and allow removal of individual upcoming queue entries.
- **Density:** list covers are 40px (48px in «موسیقی من») and track rows at
  least 56px tall; controls
  stay compact visually but every touch target is still at least 48px.
- **Direction:** RTL by default. Time and transport stay left to right, as
  on every player. Each lyric line takes the direction of its own text.
- The full-screen player stays dark in both themes, because its backdrop is.
- **One shell, signed in or not.** Every screen, sign-in and error
  screens included, sits on the aurora under the same brand header
  (`RhythmoBrand`), with forms and welcomes in flat glass cards. The
  listener's own collection is called «موسیقی من», never «کتابخانه».
- **Quiet lists.** Every list (songs, گنجینه, playlists, settings) reads
  the same: the count at the start of one toolbar and the tools at its far
  end; rows sit straight on the page with no panel, no lines and no
  chevrons. A row carries a badge only when it needs attention (only on
  the device, uploading, failed, or from a bot); the usual places are
  named on hover and to screen readers.
- **Settings in groups.** «حساب و تنظیمات» runs: the account, storage,
  playback, queue, journey, appearance, «این دستگاه», bots, «پشتیبانی»,
  and the ways out last. The page sets one horizontal gutter and the
  account, playback, queue and appearance share the same card and row spacing
  (`SettingsGroup`).
- **One way in.** Each place has a single entry point.
  - **Header:** the brand, search, the notifications bell and the account.
  - **Dock** (`RhythmoDock`, built on `RhythmoDockBar`): the main
    navigation, a full-width row on the page's own colour with three icons:
    موسیقی من، خانه and پسندیده‌ها. Icons show no names; each keeps its name
    for tooltips and screen readers, and a 48px target. The selected icon is
    filled and bright, the rest are muted. The mini player sits flush above
    it. Guests get the same dock with خانه، گنجینه and ورود.
  - **خانه:** puts «افزودن موسیقی» for an empty library or «ادامه بده» for a returning listener first. Discovery shortcuts follow. It also shows the newest tracks
    and what was played lately. It is capped at 880px like the library.
  - **موسیقی من:** its tabs hold پسندیده‌ها, and the «+» add button lives
    only here.
  - **حساب:** opens account details, settings and sign-out.
  - **مدیریت ریتمو:** administrators enter from the header shield. The first
    screen shows named links to moderation queues, requests and archive tools
    above account search.
- The app opens on «موسیقی من».

## Elevation & Depth

Depth is a hybrid of tonal glass and a few soft shadows. Three glass levels
(`RhythmoGlassLevel`):

- **Chrome** (blur 24, shadow): the mini player and anything floating over
  scrolling content.
- **Panel** (blur 18, shadow): grouped panels and result cards.
- **Card** (no blur, no shadow, soft border): cards and rows inside a panel
  or list.

### Shadow Vocabulary
- **Lift** (`0 12px 32px #00000073`): chrome and panels only.
- **Artwork** (`0 16px 32px -12px #00000073`): the now-playing artwork,
  about 80% of the column wide, with an 18px radius. It holds still while
  playing and paused alike.

### Named Rules
**The Blur Budget Rule.** At most two blurred layers are on screen at once,
and list rows are never blurred: blur costs frames on low-end phones.

## Shapes

- **Controls** (buttons, fields, list tiles): 14px.
- **Surfaces** (cards, menus): 18px.
- **Panels and dialogs**: 24px.
- **Sheets**: 28px on the top corners only.
- **Artwork tiles**: about 27% of their size.
- **Pills** (999px): only the tab indicator and small chips.

## Components

All live in `lib/core/design/` and are exported from `design.dart`.

- **Buttons:** the Material 3 buttons, styled by the theme.
  - Filled (one per screen), tonal, outlined, text and icon buttons.
  - Every one is at least 48px and shows a 2px ember ring under keyboard
    focus.
  - Disabled buttons fade but keep their shape.
  - The add button is the single icon-only «+» (from #251); new add actions
    join its menu instead of adding buttons.
- **RhythmoTrackRow:**
  - Layout: artwork tile, title, the artist (or where it plays from), then
    supporting detail such as the file size, then actions.
  - At least 56px tall, with single-line ellipsis in any script.
  - The playing row uses the ember container tile with a waveform.
- **RhythmoSectionHeader:** a title (marked as a heading for screen readers),
  an optional subtitle and an optional trailing action.
- **RhythmoStateView:** the empty, error (`.error`) and loading (`.loading`)
  states.
  - Each has a badge, a title, a message that says what to do next, and at
    most one action.
  - Errors and loading are announced to screen readers.
- **RhythmoSheetFrame + showRhythmoSheet:** every bottom sheet has a heading row
  and a body. Scrollable bodies end with the bottom inset.
- **showRhythmoConfirm:** confirmation dialogs. «انصراف» is the safe default
  and takes keyboard focus; destructive actions are drawn in the error colour.
- **GlassSurface / GlassSurface.level:** the glass layers above.
- **Selecting songs** (`song_selection.dart`): a long press starts it. The
  header becomes the count with cancel and select all, and the dock becomes
  labelled actions; both take the same space, so the list never moves.
  Covers stay. A selected row is violet with a check on its cover. Row menus,
  the add button, tabs and list controls wait until it ends; back ends it.
- **Chips, sliders, tabs, inputs, snackbars, tooltips:** themed in
  `lib/app/app_theme.dart` from the same tokens.

## Do's and Don'ts

- **Do** take every colour, radius, motion duration and spacing value from
  `tokens.dart`. `test/design_system_test.dart` fails on raw colours and
  radii anywhere in `lib/`, and on millisecond animation durations in UI
  code. Files not yet migrated are listed there, and those lists only
  shrink.
- **Do** run every animation through `RhythmoMotion.of(context, …)` so
  reduce-motion turns it off. Use `standard` easing for most changes and
  `emphasized` for arrivals.
- **Do** test new UI at 360px with a 34px gesture inset, and at a desktop
  width.
- **Don't** add a second accent, gradient text, or blur on list rows.
- **Don't** use emoji or Unicode glyphs as icons. Use `RhythmoIcons`
  (Phosphor) only, never Material `Icons.*`.
- **Don't** put grey text on coloured containers (see *The
  No-Grey-On-Colour Rule*).
