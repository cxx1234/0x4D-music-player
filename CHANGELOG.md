# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- The album rail no longer leaves a hole under albums without a year. The caption
  area has a fixed height (two title lines plus the year), so hiding the line
  outright made those cards carry ~30pt of extra white at the bottom; a missing
  year now shows an em dash in the quiet text tier instead — language neutral, so
  it needs no ARB entry, and it reads as "no data" rather than as content.
- A multi-disc album's disc header is one notch quieter: its accent is the theme
  colour with HSL saturation at 85% instead of the full `primary`, which read too
  loud next to the neutral section headers elsewhere. Hue and lightness are
  untouched, and the colour is still the only place in the app that mixes
  all-caps with wide tracking.
- Importing a playlist now logs which entries it could not match. The summary
  line only reported a count (`skipped=4`), with no way to tell which four songs
  were dropped; it now also splits the count into `notFound` and `ambiguous`, and
  each skipped entry gets its own `warning` line with the `#EXTINF` label, the
  duration and the resolved path — the resolved one, so a relative entry shows
  where it was actually looked up. A skipped path that still exists on disk is
  called out as "not in the library (rescan?)", which is the usual cause: the
  folder has not been scanned yet. At most 20 entries are listed, with the
  remaining count in a closing line, so a long playlist cannot flood the log.
  Entries repeated inside the file are counted as duplicates instead of showing
  up twice.
- Comfortable rows are 64pt with a 48pt cover — Material's two-line *dense* tier
  (`8 + 48 + 8`) instead of the 72pt spec size. That size is built for a 56pt image
  on touch and reads oversized on a desktop list, where the row was more than twice
  the height of a macOS Music track row. `verticalPadding` had to drop to 8 as well:
  `ListTile` treats it as another lower bound on the height, and 16 pushed the row
  to 70 no matter what `rowHeight` said.
- Row typography is Material 3 tokens again, shared by song, artist and settings
  rows: the title is `titleMedium` (16 / w500 / +0.15 / 1.5), the subtitle
  `bodySmall` (12 / w400 / +0.4 / 1.33) and the track number / duration
  `labelSmall` (11 / w500 / +0.5 / 1.45). This deliberately departs from the roles
  `ListTile` applies by default — `bodyLarge` (16 / w400) over `bodyMedium`
  (14 / w400) — because those two body sizes are 2pt apart at the same weight and
  read as one size on a 1x desktop display. 16 : 12 is a visible two-step ramp, and
  the extra weight on the title separates it further. The smaller meta text also
  keeps three-digit numbers inside the 24pt number slot, where 14pt overflowed it.
- Settings rows now read those same styles instead of their own `bodySmall` forced
  to 11pt, so the settings page and the song lists finally agree (and nothing in
  the app is 11pt body text any more — the only 11pt token is `labelSmall`).
- The explicit gap between title and subtitle is gone: the line heights carry it,
  and the settings rows never had one.
- Cover corner radius dropped two steps: `coverSize × 14%` → `9%` (5 at 56), which
  reads sharper on the larger artwork.

### Fixed
- Switching the player's right panel (lyrics ↔ queue) no longer shows both panels
  at once. They were cross-faded while each also slid 12% in the opposite
  direction, and since neither panel paints a background (the blurred cover shows
  through), for about 120ms two sets of lyrics were stacked on top of each other
  and moving apart. Both layers now share one animation controller and are cut by
  the same vertical seam, so every pixel belongs to exactly one panel; the
  incoming panel drifts 16pt with the seam while the outgoing one stays put.
- The lyrics / queue pills in the player's top bar now animate: background,
  shadow, icon colour and label width all follow one 0→1 over 180ms, so the
  label is never wider than the pill it sits in. Before, the pill snapped to its
  new width on the same frame the panel started moving.
- The seek times under the progress bar use `onSurfaceVariant` instead of the
  body text colour. At 16:1 they were the darkest small text on the page —
  darker than the artist name above them — which inverted the hierarchy.
- A multi-disc album's disc header keeps a wider gap between the disc label and
  its number: an EN SPACE (U+2002) instead of a plain one, which is only ~4pt at
  14pt and left the number glued to the word.
- A multi-disc album's disc header is localized: `DISC 1` was a hardcoded English
  literal, so the Chinese UI showed it too. It is now `DISC {n}` in English and
  `光盘{n}` in Chinese, through the usual ARB key.
- Clicking the scrollbar track pages again. `IndexScrollbar` replaces the
  framework scrollbar, and with the drag-only gesture set a plain click did
  nothing at all — the "jump to the track position" branch only ran once a drag
  was recognized, so the class doc promised a click behaviour that did not
  exist. A clean click on the empty track now scrolls by 0.8 viewports in
  100ms `easeInOut`, exactly what `RawScrollbar` and `ScrollAction` do; clicking
  the thumb itself still does nothing but grab it, and press-and-drag keeps
  jumping to the touched position. It is wired to `onTapUp` rather than
  `onTapDown` so the two gestures stay mutually exclusive in the arena — with
  `onTapDown`, every drag would also page first.
- The drag-to-position mapping used the whole track height, but the thumb can
  only travel `trackHeight - thumbHeight`. That was exact at the very bottom and
  drifted everywhere else, most visibly on short tracks; the thumb's centre is
  now placed under the pointer.
- The "Delete playlist" confirm dialog's danger button no longer draws its label
  in the theme color. It overrode only `backgroundColor: error`, while
  `FilledButton` keeps its default `onPrimary` foreground, so the text did not
  pair with the error fill; the playlist page and the playlist detail page now
  pass `foregroundColor: onError` as well, which also makes the pressed/hovered
  overlay follow the text color instead of the theme accent.
- Importing a playlist no longer crashes when the picker returns several files.
  The dialog allowed multiple selection, but the import flow then read
  `files.single`, which throws once two `.m3u8` files are chosen (import maps one
  file to one target playlist, so multi-select has no meaning there). The picker
  now uses `FilePicker.pickFile`, which turns the native panel into a
  single-selection dialog, and the path comes from a nullable `PlatformFile`
  instead of a one-element list.
- The playlist page's empty state (icon, "No playlists yet" and the "Tap + in the
  top right" hint) now sits centered in the space left below the Favorites card
  instead of hugging the card with a large gap underneath. It is laid out in a
  `SliverFillRemaining` and centered, so it matches the empty states on the
  library, favorites and playlist detail pages.
- Opening the now-playing page no longer mounts the lyrics/queue panel on the
  reveal animation's first frame. A route's first frame is built offstage, where
  `ModalRoute.animation` points at `kAlwaysCompleteAnimation` (value 1.0); the
  reveal progress mirror snapshotted that placeholder in `initState` and wrote
  it to the shared progress notifier, so `_RevealGate` saw progress >= 0.55
  before the animation had even ticked and mounted the panel immediately. The
  0.55 threshold was there to keep the panel's layout and paint out of the first
  half of the reveal, and the panel stayed mounted throughout the animation
  instead — several dropped frames every time the page opened. The mirror now
  only follows the controller's ticks. In a probe run on Skia this cut slow
  frames in the reveal from 8–9 of ~20 to 5 of 24.

## [0.5.11] - 2026-12-06

### Added
- Loading states are consistent again. A shared `LoadingState` (24px, 2px stroke,
  fades in after 120ms so quick queries no longer flash) replaces the bare
  spinners on detail pages, favorites, the log page and the add-songs sheet, and
  the library, album, artist and playlist pages keep their toolbar while loading
  and show a skeleton in the content area instead. The skeletons reuse the real
  row height, density and grid size, so nothing jumps when the data arrives.
- The cover grid size is now reachable without opening Settings: an icon in the
  album and playlist toolbars opens the four tiers with the current one checked,
  and macOS gained a View menu holding both "List Density" and "Grid Size"
  submenus (checked on the active value). All three places read and write the
  same setting.
- Settings › Appearance gained a "Grid size" choice (Small / Medium / Large /
  Extra large) for the album and playlist cover grids. Medium is the previous
  fixed 260pt cell, so nothing changes on upgrade; Small fits about one more
  column on a 1440 window, Large and Extra large trade columns for bigger
  artwork. Each tier also raises the cover decode size (up to 460pt), which the
  grids used to clamp at 256pt, so large cells no longer look soft.

### Changed
- The album and playlist cover grids start 16 below the toolbar divider, matching the
  left and right insets. Grid cards have no internal padding, so the previous 8 read
  as a visibly smaller gap than the sides.
- Song rows got a symmetric `contentPadding` of 16 — Flutter's M3 default is
  `start 16 / end 24`, which disagrees with the M3 token (16/16,
  flutter/flutter#141919). Their list container adds 16 on the left and 14 on the
  right, so row content starts at 32 (one step further in than the title and the
  grid cards) while the 14 matches the scrollbar hit width, keeping the thumb off
  the row highlight. The library folder cards share that same container inset, so
  their outline and the row highlight band sit on one edge.
- Song rows read denser. The comfortable row keeps its 72pt height while the cover
  grows to 56 and the text block shrinks to ~34 (title 15 / w500 / no tracking /
  1.25 line height, subtitle 12.5 / no tracking / 1.2), which is exactly Material's
  list spec rhythm — `8 + 56 + 8 = 72` — and takes the cover-to-text ratio from 1.1
  to 1.65, so the artwork leads the row. M3's `bodyLarge` is 16 / w400 / +0.5
  tracking / 1.5 — reading typography whose two-line block was taller than the
  cover inside a 72pt row. The artist list uses Material's avatar size instead of
  the cover size — a 40pt circle with the initial scaled proportionally (32pt in
  the compact tier, where 40 would leave only 4pt of breathing room) — because the
  list item spec gives images 56 and avatars 40. Rows also pin
  `visualDensity: VisualDensity.standard`:
  macOS themes default to compact, which clamped the leading block to 48
  (squashing a 56pt cover into 56×48) and shrank the title gap from 16 to 12.
- Fixed a crash when the play queue was switched to sorting mode: the reorderable
  list requires the item's own key, and it was sitting on the `SongTile` inside a
  wrapping `Opacity`. Queue rows are now a `QueueRow` widget that carries the key,
  which also makes the row's four leading states (checkbox, drag handle, playing
  icon, index) testable in one place; the handle itself is shared with the playlist
  detail page through `RowDragHandle`.
- The artist detail page's album cards follow the grid cards now: 200pt wide
  covers flush against the card edge instead of 2pt inside (the two 8pt radii used
  to be offset and the corners looked doubled), radius 12, an 8pt gap between
  cards, a 14pt medium title instead of 12pt semibold, and the year as a plain
  12pt subtitle in the same weight, with no `(2024)` brackets. The caption is
  inset 8 on both sides and 8 at the bottom — the bottom inset is what keeps the
  year clear of the 12pt corner radius, which used to clip it — and the year now
  follows the title instead of being pinned to the card bottom, so a two-line title
  pushes it down. The card uses `CardSurface`'s default look — `surfaceContainerLow`
  fill, the faint bottom shadow and the 1px `outlineVariant` hairline — the same
  treatment grid cards, the bottom bar and the folder strips use; a hairline alone
  left it blending into the page. The rail height is derived from the card
  constants rather than a hand-tuned 240, plus 3pt of shadow room — a horizontal
  list stretches its items to the full viewport height, so without it the card's
  bottom hairline shadow was clipped at the rail's edge.
- The artist detail page puts its album cards and song rows on the same 40pt line
  the other detail pages use for their track content (the song list gained a 24pt
  container inset, the card rail moved from 28 to 40), so artwork lines up across
  pages. Section titles stay at 16 and the hero name at 26 — that page keeps its
  own three-tier rhythm.
- Detail pages line their song list up with the header again: the list now starts
  at 40 (a 24pt container inset plus the row's own 16), which is where the header
  block and the collapsed bar's stats line sit. Before, rows were 8pt to the left
  of both, and the offset showed up right when the header collapsed.
- Cards no longer blend into the page, and the fix is brightness-specific. In dark
  themes they use `surfaceContainerHigh` (Material's dark containers step *up*, so
  the card floats: #353535 against a #141414 page). In light themes they use
  `surfaceContainerLowest`, because Material's light containers step *down* and
  `surfaceContainerHigh` reads as a grey-violet slab on a near-white page. Either
  way the bottom bar, player bar and Now Playing bar stay on
  `surfaceContainerLow`, so cards sit above the chrome instead of sharing its
  colour, and the card hairline drops from 60% to 40% opacity — it sharpens the
  edge instead of drawing it.
- Row highlights — both the current-track tint and the hover wash — are rounded
  blocks now (radius 8, Material's `shape.corner.small`) instead of full-width
  bars, matching the rounded blocks used elsewhere. It is a deliberate departure
  from the list item container token, which is square.
- The gap between a row's cover and its title is back to 16: the extra 8 that was
  added for a small cover no longer fits the larger artwork, so
  `ListDensity.leadingEndPadding` is gone and `horizontalTitleGap` alone decides
  the spacing. The row keeps its own 16pt start padding (M3's leading-space is
  measured inside the highlight band), so covers still sit at 32.
- The playlist detail page no longer numbers its rows; its cover column now starts
  where every other song list starts instead of one slot further right. Only album
  detail (where the track order carries the `DISC N` grouping) and the play queue
  (where a row's position is its meaning) still show numbers. In reorder mode the
  whole row drags (it used to be the small cover slot only), the cover cross-fades
  into a drag handle of the same size over 180ms, and the ⋮ button greys out
  instead of disappearing — clicks no longer play there, but hover and the row
  geometry stay put.
- Page chrome and content share one inset, 16: titles, toolbar actions, scan
  banners, Settings cards, grids and skeletons all start at the same line. 24 was
  tried in between (16 read as glued to the 90pt icon rail) and dropped again once
  the rows were given their own padding — against a 32 row content edge the grid
  looked over-indented. The detail header (40) and the artist hero name (26) keep
  their own insets on purpose; a one-sided 8px gutter next to the rail was tried
  and dropped too, the asymmetry read as too wide.
- Cards carry a 1px `outlineVariant` border at 60% opacity. In the dark theme the
  card fill sits only one step above the page colour and the hairline drop shadow
  is invisible, so the border is what keeps the grid, the favorites card and the
  library folder rows from melting into the background. It is painted as a
  foreground decoration, so an opaque cover no longer hides its inner half or
  leaves dark notches at the rounded corners.
- Album and playlist grid covers are square again. Grid cells are now sized as
  "cell width + caption height" (`CoverCard.kCaptionHeight`), so the square
  artwork is no longer scaled to a slightly taller box and cropped left and
  right; the previous fixed 0.76 aspect ratio cut 2-5% of the cover's width,
  more so in wider columns. Larger system text sizes let the caption grow and
  shrink the cover instead of overflowing the cell.

## [0.5.9] - 2026-12-05

### Added
- The Go menu now leads with Back (⌘[), greyed out when the current route stack
  cannot pop, matching Finder's Go ▸ Back. Dialog and popup routes count as a
  level, so Back closes them too.
- ⌘1…⌘5 (Ctrl+1…5 elsewhere) switch between the library, albums, artists,
  playlists and settings tabs, and macOS gains a Go menu with the same five
  entries, checked on the active tab. ⌘0 (Ctrl+0) opens the Now Playing page
  through the same reveal animation as clicking the mini player; it sits in the
  same Go menu, above a separator, since it is the "zero-th page" next to the
  five tabs. Switching from a detail page or a dialog
  returns to the main window first, and switching from the Now Playing page
  plays its retract animation instead of snapping away.
- ⌘F (Edit ▸ Find…) now focuses the search field of the current tab. Pressing it
  again focuses the field and selects the existing query, and pressing it while
  the field is collapsing reopens it instead of closing the search. Detail pages,
  the Now Playing page, settings, dialogs and popup menus ignore it silently, and
  non-macOS platforms use Ctrl+F. The search is per tab: library, albums, artists
  and playlists each react only when they are the active tab.

## [0.5.8] - 2026-12-05

### Added
- Settings › Appearance gained a "List density" choice. "Compact" uses 48px rows
  with a 32px cover and folds the title and artist onto one line
  (`Title · Artist`), fitting about 50% more songs on screen; "Comfortable"
  keeps the previous two-line 72px rows and stays the default. It applies to the
  library, artist, favorites and playlist detail lists. The album detail track
  list is always compact, since its disc/track table reads better one line per
  track. Compact rows give the cover a wider gap before the title (24 instead of
  16), and the mini equalizer on a playing cover scales with the artwork.
  Numbered rows use the same gap between the track number and the cover as
  between the cover and the title, with numbers right-aligned so the gap no
  longer shifts with 1-, 2- or 3-digit numbering. The track-number column keeps
  the same width in both densities, so the number stays put when switching
  modes; the playlist detail cover follows the row density too. The now-playing queue is always compact (48px,
  one line per track), since it is a dense, cover-less list; its scroll-extent
  math reads the same density value.
  Settings rows, the play queue and the cover grids keep their own spacing.

### Changed
- Artist rows follow the density: comfortable keeps the two-line layout (name,
  then "N songs · M albums" underneath), while compact moves that summary to the
  end of the single-line row, just before the chevron.

## [0.5.7] - 2026-12-04

### Added
- Album and playlist grid cards expose their actions on the artwork on desktop.
  Hovering a card, or tabbing into it, fades in a play button in the middle of
  the cover and a "more" button in its bottom-right corner (160ms). Both scale
  with the card (play button 40-64, "more" 16-26) so they no longer dominate a
  narrow grid cell. Play starts the whole album/playlist through the same path
  as the menu entry, and the "more" button opens the same card menu as
  long-press and right-click. The play button uses a muted theme tint at rest,
  then grows 8% and turns fully opaque under the pointer.
- Album cards gained a long-press menu entry, so touch users keep a way into the
  card menu.
- Artist rows expose "play all" on the initial-letter avatar on desktop. Hovering
  the avatar, or tabbing onto the row, fades the letter out and a play button in
  (160ms, with tooltip), so a whole artist plays without opening the detail page.
  The play button only takes its own hit area: clicking the avatar without the
  reveal still opens the artist. Touch platforms build no play state, and artists
  without songs keep the plain avatar; the row's context menu shares the same
  playback path.

### Changed
- Album and artist detail rows no longer repeat what the page header already
  says: album rows show only the artist, artist rows only the album. Both modes
  fall back to the other field when it is missing, so no row loses its subtitle
  line. `SongTile` gained `subtitleMode` (`artistAndAlbum` / `artistOnly` /
  `albumOnly`, default unchanged for the library, favorites, playlist detail and
  queue lists).
- The "more" button moved out of the text block onto the cover, so grid card
  titles now use the full card width. On touch platforms neither cover action is
  built (matching Apple Music): long-press opens the menu and tapping the card
  still opens the detail page.
- Tooltips across the app now wait 400ms before appearing and stay for 3s
  instead of showing instantly for 1.5s, so sweeping the pointer over a row of
  buttons no longer machine-guns them. The timing lives in the tooltip theme;
  only the distance is per-widget, and the cover play button sits 40px below its
  larger circle.

### Fixed
- The card menu button's ink highlight is now clipped to a circle instead of a
  square.

## [0.5.6] - 2026-12-03

### Added
- Play counts are now recorded. A track counts as played once its position
  reaches `min(half its duration, 30s)`, so browsing or skipping through songs no
  longer inflates the numbers. The `playCount` column was previously never
  written, which left the library's "most played" sort ordering an all-zero
  field. Each pass counts once; repeat-one and "previous" restarting the current
  song count as a new pass, while paused state, load windows and failed loads
  never count.

### Fixed
- The Now Playing page can no longer end up with a permanently blank right half:
  if the lyrics never leave the loading state, the panel is revealed anyway
  after 500ms.
- A force rescan triggered from Settings while another scan is running now says
  "A scan is already running, please wait" instead of silently doing nothing.
- Detail page top bars no longer raise an uncaught async exception when the
  window channel is unavailable; the failure is logged and the bar keeps working.
- Retrying startup after a failed launch now disposes the services created by
  the failed attempt, so no orphan audio engine keeps playing in the background.

### Changed
- The lyrics/queue panel of the Now Playing page now mounts halfway through the
  reveal animation instead of after it, so it rises together with the page
  rather than popping in at the end.
- Lyrics are cached per source (external `.lrc` by path, embedded lyrics by
  audio path) with modification-time invalidation, including the parsed document
  for each translation setting, so returning to a song or toggling the
  translation row no longer re-reads the file or re-parses it.
- The bottom bar reveal fallback height now matches the real band (64 instead of
  140) and the real height is re-measured for a few frames, removing a visible
  jump at the end of the band phase.
- The lyrics settings preview pauses its ticker while scrolled out of view and
  resumes without restarting the loop.

## [0.5.5] - 2026-11-30

### Added
- Detail headers now take a title style. Albums keep the large, ultra-light
  `displaySmall`/`w100` title; playlist detail and favorites use a new `bold`
  style built on the theme's `headlineLarge` at `w700`, so list-style pages get
  a slightly smaller, heavier page name. Both styles still shrink one step when
  the title wraps to two lines (36→26 and 32→24).

### Changed
- Clearing the play queue no longer leaves the Now Playing page without
  controls. The bottom band stays: previous/next are disabled, the progress
  slider is disabled, volume and the sleep timer keep working, and the play
  button starts playback with the whole library from a random position
  (the shuffle toggle is left untouched, so the following tracks keep the
  library order). The empty state offers the same action as a "Play random from
  library" button and reports an empty library instead of doing nothing, and the
  hint no longer tells the user to pick a song elsewhere.
- Song lists on the album, playlist and favorites detail pages now start 16px
  below the detail header instead of 4px, so the highlighted current-track row
  no longer sits flush against the header's bottom border. The inset lives in
  `kDetailSongListPadding` and applies to both the normal and the reorderable
  playlist list.

## [0.5.4] - 2026-11-30

### Added
- The Now Playing page paints a blurred copy of the current cover behind the
  whole page, app bar included; the app bar turns transparent and the bottom
  control band stays opaque. A top-to-bottom surface scrim (0.68 / 0.82 / 0.95)
  keeps the bar and info block tinted while the lyrics and queue areas fall back
  to near-neutral, so every text colour stays on the theme palette instead of
  needing an adaptive hero-style tint. The backdrop decodes the cover at most
  720px wide (the 48px blur hides the rest) and sits in a `RepaintBoundary`, so
  it rasterises once per track rather than on every lyric frame.
- The lyrics toolbar (title, translation, text size, settings) now fades in only
  while the pointer is over the lyrics card, matching the hover-only scrollbar.
  The hidden state ignores the pointer and keyboard focus, the text-size menu
  pins it open, and touch platforms keep it always visible. It also paints no
  background, so the page backdrop shows through untouched.

### Changed
- The info card cover carries the same three-hairline bottom shadow as cards and
  the bottom band, and the file info row splits the codec into a softly filled
  capsule on the left with sample rate / bit depth right-aligned (and dimmer
  than the title).
- The artist - album line gives the album all of the remaining width (the artist
  is capped at half), so long album names reach the like button instead of
  stopping halfway; the link hover tint is limited to the text itself.
- The vertical info card can shrink its cover to 240 in the wide layout before
  falling back to the horizontal card (380 in the narrow layout). A 500-wide
  info column in a shorter window now stays vertical with a ~260px cover instead
  of switching to a 168px cover beside the text. Switch thresholds are 412 / 552
  content height.
- The queue fades its rows to transparent at the scroll edges through a
  `ShaderMask` instead of painting a surface-coloured gradient, which used to
  leave a hard light band across the new backdrop. The fade state is now also
  computed on mount and on `ScrollMetricsNotification`, not only on scroll.
- The lyrics / queue capsules in the player app bar keep the card shadow when
  selected and drop both the shadow and the outline when not, leaving the
  unselected tab as a bare icon.
- The karaoke fill for sung words is `primary @ 0.85` in the light theme (0.5 in
  dark) so the sung part stays distinct from the unsung text over the backdrop.

## [0.5.3] - 2026-11-29

### Changed
- The artist page opens with a hero banner instead of a bare name: the newest
  album cover sits against the right edge with its left edge feathered into a
  blurred copy of itself, and the name draws over that tinted backdrop. The band
  is 240/260/280 tall by window height and the hero also covers the app bar, so
  the bar starts fully transparent and fades a surface background in together
  with the title. The name colour is picked between the theme's `onSurface` and
  white by measured contrast, escalating the scrim until it clears 4.5:1, so a
  dark cover under a light theme no longer leaves dark text on a dark image.
  The cover is capped at `min(0.70w, band x 1.5)` wide - uncapped, a square
  cover in a 1440px window keeps only the middle 26% of its height. Artists
  without art get half a CD standing behind the 1px `outlineVariant` line that
  closes the band. The app bar title now appears when the name starts to be
  clipped by the bar (threshold = hero height - name height - 24) rather than at
  a fraction of a name block, and the sticky Songs row moved down by the bar
  height because the body now extends behind it.
- The album detail header paints the album cover blurred behind its expanded
  block, the same backdrop the artist hero uses, so the two detail pages read as
  one family. The blur sits in the expanded layer rather than the animating box,
  so it rasterises once and is only clipped away as the header folds; its opacity
  follows the fold progress, leaving the collapsed row on plain surface. A 0.70
  surface scrim keeps the small `bodyMedium` rows readable over both light and
  dark covers, so the text colours stay on theme. The album page also extends its
  body behind the app bar, so the bar starts transparent over that backdrop and
  fades its surface background in as the header folds; the header takes a
  `topInset` of the bar height and the backdrop reaches up through it, which
  keeps the collapsed row flush under the bar.
- Detail header titles grew to `displaySmall` at `w100` (36px ultralight) so the
  album, playlist and favourites headers match the artist hero, and they drop to
  26px when the name needs a second line. The drop is measured with one
  `TextPainter` pass, not guessed: at 36px two lines are 88px tall, taller than
  the smallest tier's cover (170), which used to push the play-all button out of
  the header box and let it overlap the info row. The header also takes its
  expanded height as `max(tier height, measured content height)`, so an unusual
  text scale can still grow it instead of clipping.
- Long artist names shrink instead of being cut at the ellipsis. The hero name
  walks a `45 -> 36 -> 32 -> 28 -> 24 -> 20` ladder with one `TextPainter`
  layout per step and keeps the first size whose two lines fit both the column
  width and the band height; only a name that still does not fit at 20px falls
  back to `maxLines: 2` with an ellipsis. Same rule as the detail header titles,
  so both pages behave alike.

## [0.5.2] - 2026-11-29

### Added
- Detail headers spell out the total playing time next to the song count
  (`12 首歌曲 · 43 分钟` / `12 songs · 43 minutes`), and the album header appends
  the release year to the artist line (`Artist · 2019`). The total sums
  `songs.durationMs`, ignores tracks whose duration is unknown, keeps the bare
  count when none is known, and rounds up to one minute rather than showing
  zero. Unit text is localised through `durationMinutes` / `durationHours` /
  `durationHoursMinutes`, and the year stays hidden when `albums.year` is empty
  (the scanner fills it from the first track that carries one).

### Changed
- Album, playlist and favourites details collapse their header while scrolling.
  Past 12px the header animates in 220ms from the full block - cover, big title,
  meta line and play-all underneath - into a 56px row with the meta text stacked
  on the left and play-all on the right. The text block and the play button are
  single instances that glide from their old spots into the row; both targets
  come from a one-off measurement of the expanded layout, so a wrapped title, a
  scaled font or a longer button label cannot push them off. The app bar title
  fades in because the big title is gone. Only the two ends exist (expand at the
  very top, collapse past the threshold), so it never rests half-collapsed.
  Playlists and favourites have no artist line, so their collapsed row shows the
  count and duration on one line. Collapsing hands the header's height to the
  list, which shrinks its scrollable range by the same amount, so a short list
  would hit the end, get clamped back to zero and immediately expand again
  (collapse, bounce, repeat). Such lists now keep the expanded header - there is
  nothing worth collapsing for - and an overscroll bounce never triggers a fold.
  Settings pages are unchanged for now.
- The artist detail page scrolls as one page, opening with the artist name alone
  (45px ultralight); album and song counts moved back into their section titles
  (`Albums (3)` / `Songs (12)`) and play-all stays on the Songs header where it
  was. The app bar title fades in over 220ms once the name block is halfway
  scrolled out and fades back near the top, with the threshold measured from the
  name block so a two-line name or a larger text scale still flips at the right
  point, plus hysteresis so it cannot flicker. The album rail fades out at an
  edge while there is still more to scroll that way, which also tells short rails
  apart from ones that can be swiped.
- The Songs section title on the artist page sticks below the app bar while the
  list scrolls under it, so the play-all button stays reachable in long lists.
  The stuck row is a copy in a `Stack`, sharing the same padding as the row in
  the scroll view, so it lines up exactly at the switch. It paints an opaque
  surface with an `outlineVariant` hairline (only while stuck) and is measured
  after layout, so the switch never jumps. It slides in from under the app bar
  by 8px over 150ms so the snap is invisible during a fast fling. The title's top
  padding dropped from 20 to 8 to sit against the app bar; the missing 12px moved
  into the album rail spacer, keeping the expanded spacing at 36.
- Detail headers outline the cover with a 0.5px hairline in `outlineVariant` at
  60% alpha. A cover whose dominant colour matches the surface had no edge at
  all, so the artwork dissolved into the background; the line is painted above
  the image (`foregroundDecoration`), so it holds on both light and dark covers.
  The three detail pages share the widget, so playlist mosaics and the favourites
  placeholder get the same edge.
- Multi-disc albums turn their `Disc N` label into an eyebrow: uppercase, primary
  colour, bold and letter-spaced, with no rule above it. Song rows have never had
  dividers, so a line at each disc boundary read as a table border; the type
  contrast carries the grouping on its own. The line variant was tried first and
  dropped.
- Album and playlist cards are larger and sit further apart. The cover grid aimed
  at 200 logical pixels per column with 12px gutters, so at common window widths
  each card came out 164-168 across and the artwork read as a thumbnail next to
  the row-based screens. It now aims at 260 with 16px gutters: 6 columns and
  ~221-wide cards at a 1440px window, still clamped to 2-8 columns, and the
  cached-cover decode width stays a match.
- The detail header above album, playlist and favourites track lists now scales
  with the window. A fixed 140px cover left too much empty space in tall windows
  and took a fifth of the list in short ones, so `resolveDetailHeaderLayout()`
  picks one of three tiers by window height: 170 with 22px vertical padding
  below 820, 180 with 28 up to 1080, and 210 with 32 above. The title moves up
  the type scale (`titleLarge` to `headlineSmall`) and the text column centres
  against the cover. The cover is built through `coverBuilder(size, radius)`, so
  the header owns the only copy of the size and the three call sites cannot
  drift from it.

## [0.5.1] - 2026-11-29

### Added
- Playlists can now be carried between devices. An exported `.m3u8` is a list of
  absolute paths, and import matched them with a single exact `file_path` lookup,
  so any difference in the music root - another user, another mount point, a
  renamed folder - left every entry unmatched. Import now matches in tiers and
  only accepts a tier when the candidate is unique: exact path; then a normalised
  path (case-insensitive on macOS and Windows, with `~` and `file://` expanded);
  then album folder plus file name with the extension ignored; then the metadata
  fingerprint. Each tier falls through to the next instead of guessing, and
  entries that stay ambiguous are reported as unmatched.
- The same song can sit in a different container on each device (`.m4a` or mp3 on
  the phone side, `.flac` at home). Path, extension, size and bitrate all differ
  there, so matching ends at a fingerprint: the `#EXTINF` text compared
  case- and punctuation-insensitively against `artist - title`, durations within
  ±1 s with ±3 s as a fallback, and the album used to break ties. Exports now
  write `#EXTINF:<secs>,Artist - Title` plus `#EXTART` / `#EXTALB` instead of the
  title alone, and the parser keeps those lines, which gives the fingerprint
  enough to work with.
- When one logical song exists locally as several copies, a deterministic rule
  picks one (lossless first, then the lowest id), so importing the same file
  twice yields the same playlist.
- The import sheet reports how many entries were matched by metadata rather than
  by path, so "12 of 20 songs" no longer goes unexplained.
- The song info panel has a `Bit depth` row, and the now-playing info card's
  technical line reads `M4A (ALAC) | 96 kHz | 24 bit`. The depth comes from FLAC's
  `STREAMINFO` block or ALAC's magic cookie. The codec now comes from the parser
  rather than the file extension, so `ALAC`, `AAC-LC`, `HE-AAC`, `Opus`, `PCM`
  and friends are shown too; it is only appended when it adds something, so
  `MP3` and `FLAC` files are not labelled `MP3 (MP3)`. Lossy files have no bit
  depth, so that part stays hidden. `songs.bit_depth` and `songs.codec` are added
  by schema v7, and existing rows keep them empty until a force rescan re-parses
  them

### Changed
- The song info panel shows every bitrate in `kbps`, including lossless files that
  used to switch to `1.04 Mbps` at the one-megabit mark. One unit per column keeps
  the values comparable at a glance, and a rounded `kbps` figure is precise enough
  to tell bitrate tiers apart.
- The library paints before the quick sync instead of after it. That sync's
  synchronous part measured 35-158 ms on a real library and competed with the
  first frame on launch. The song list already comes from a live query, so the
  first screen is notified before the work starts and the sync now runs once the
  frame is done (guarded by `isDisposed`, since the view model can go away while
  that frame is pending).
- Lyrics are parsed on a background isolate now. The detection regexes, the
  bilingual split and the per-line parse all ran synchronously and held the UI
  isolate for tens of milliseconds right as the player page opened, which showed
  up as a visible gap before its first frame. A result that arrives after the
  song changed is discarded, and an environment that refuses isolates falls back
  to parsing inline, so lyrics never go missing.
- Import reads the library once and builds in-memory indexes instead of issuing
  one `SELECT` per entry, which matters for long playlists on large libraries.
- The pinned `audio_metadata_reader` fork moves to `3ff5d5e` on its `app` branch.
  It merges the two upstream commits made after 1.8.1 (Ogg/Opus duration read from
  the stream tail instead of a full page walk; MP4 metadata kept when a tagger
  appended non-box bytes after the last box) and adds fork-only work: a `codec`
  name for every container, `bitDepth` and `channels` for FLAC and ALAC, the
  decoded channel layout from AAC's `esds`, and a real average bitrate for FLAC
  and MP4 taken from the audio frames or the `stsz` sample table instead of
  `bitDepth × sampleRate`. `albumArtist` and embedded lyrics are unchanged

### Fixed
- Repeat-one stopped updating the interface after the first pass. The native
  loop kept the audio playing, but `audioplayers` marks its own player as
  `completed` on every lap and stops the position updater, so the progress bar
  and the lyrics froze while the sound went on. The play/pause button also
  stopped reacting: it shows the play *intent*, while the UI only rebuilt on the
  engine's state, which had already gone false. Single-track repeat now lives in
  `PlayerService` (seek to zero, then play) and the engine no longer loops, so
  the position stream and the player state are restored through the normal
  entry points. Repeat is therefore identical across engines, and `AudioEngine`
  lost its `setLoopSingle` capability. The player UI now also rebuilds whenever
  the play intent changes, not only when the engine state does.
- Importing a playlist could silently add songs whose files were deleted. The
  per-entry lookup ignored `is_available`, so a stale row matched and was
  inserted, while the playlist view - which filters on `is_available = 1` - kept
  it hidden. Matching now runs against available songs only.
- MP3 files tagged only with APEv2 lost their bitrate, sample rate and duration.
  APEv2 is a tag, not a container: the parser checked for it before the MP3
  detector, so such a file was handed to the tag-only APE reader and its audio
  properties came back empty. Container signatures are now checked first and
  MPEG audio always goes to the MP3 parser, which merges a trailing APEv2 tag
  itself. The same fix stops a WAV or MP4 that ends with an ID3v1/APEv2 trailer
  from being misdetected. Existing rows recover these values on a force rescan
- Duplicate entries inside an `.m3u8` inflated the reported import count, because
  the insert step skips songs already in the target playlist. They are now
  de-duplicated before counting and reported separately from unmatched entries.

## [0.5.0] - 2026-11-19

### Added
- Every song menu - the library, album, artist, playlist and favorites lists, the
  queue's context menu and the now-playing card - now ends with "Song Info". It
  opens a read-only dialog with the file details (format, average bitrate, sample
  rate, duration, size, modified/added dates and the full path, selectable and
  copyable), the tags (title, artist, album, album artist, year, genre, track and
  disc number, lyrics source) and playback statistics (play count, favourite).
  Empty values hide their row instead of showing a placeholder, and a file the
  scanner has marked unavailable gets a warning banner.
- The bitrate shown is the file's average (`size × 8 ÷ duration`), not the
  parser's `bitrate` field: for FLAC that field is the PCM bit depth × sample
  rate (always 705.6 kbps at 16-bit/44.1 kHz), which would misreport the file by
  up to 40%. See `docs/Pitfalls.md` C17.
- The dialog is only a shell around a pure `SongInfoView` fed by a flat
  `SongInfoData` snapshot, and entries pass a song id rather than a `Song`
  object, so the panel can later move into its own window without touching the
  data layer (`docs/UI-Rules.md` §18).
- Not covered yet, because the metadata reader does not expose them: bit depth,
  channel count, and ALAC vs AAC for `.m4a` (shown as `M4A`); track/disc totals
  and the language tag are parsed but not stored. Tracked in `docs/TODO.md` §5.

### Changed
- Library screens now keep themselves up to date. The album grid, artist list,
  playlist list, the album/artist/playlist detail pages and 我的收藏 subscribe to
  drift `watch*` queries instead of re-querying on tab switches or folder-watcher
  events, so an open page reflects new or removed files, tag edits, playlist
  changes and favourite toggles as soon as the write lands. This fixes detail
  pages that stayed stale until they were closed and reopened. Subscriptions are
  owned by `PageViewModel.trackStream` (cancelled on dispose), the playback queue
  is still pruned against the live song list, and the `active` flag that used to
  force a reload when switching tabs is gone from the browse pages.

## [0.4.2] - 2026-11-13

### Added
- Playback notices now also cover resuming. With the window closed or the app in
  the background, pressing play after a pause shows a banner for the track that
  started again: the song title, a "Resumed playing" subtitle, artist/album and
  the cover. It reuses the track-change notification id, so it replaces the
  banner already in Notification Center instead of piling up a second one.
- Resuming is only reported for user gestures - the in-app play buttons, media
  keys, the system Now Playing panel and the menu - because the signal is emitted
  from `play()`/`pause()` themselves. Automatic advances, queue end, sleep-timer
  fade-out and failed loads never fire it, so the banner cannot appear while the
  app is changing tracks on its own.
- The existing Playback setting now governs both banners: "Show system
  notifications for track changes and playback resume". The stored key keeps
  reading the old `showTrackChangeNotification` value, so existing settings files
  need no migration.

### Changed
- Opening the now-playing page no longer drops frames. The reveal transition used
  to start on the same frame that built the page, so an 80ms build consumed the
  first fifth of the animation; it now starts one frame later, with the page
  already laid out, so the motion plays from 0 to 1 continuously. The page and
  its body were also given their own repaint boundaries, which keeps the
  per-frame scale/clip from re-rasterising the whole window (raster median
  28.6ms → 19.9ms), and the lyrics/queue panel is now mounted only after the
  reveal has finished *and* the lyric document is ready — it used to be built
  inside the scaled subtree and re-laid out on every open. Measured on a 2018
  Intel MacBook Pro (Skia): first frame 78–88ms → 22–23ms, frames over budget
  during the reveal 14–16 → 0. The panel mount itself still costs one ~105ms
  frame because `flutter_lyric` lays out every lyric line eagerly; that is
  tracked in `docs/Performance-Optimization.md` §1.7
- The pinned `audio_metadata_reader` fork moves to `4ac4718` on its `app` branch
  (renamed from `feat/album-artist`), which merges the two upstream commits made
  after 1.8.1: Ogg/Opus duration now comes from the last page of the stream instead
  of walking every page (a long file no longer costs a full pass at scan time), and
  MP4 files keep their metadata when a tagger appended non-box bytes after the last
  box. The fork-only `albumArtist` and embedded-lyrics support is unchanged —
  verified against the `test/music` set for mp3, flac and m4a

### Removed
- The `android/`, `ios/` and `web/` platform folders. None of them was ever more than
  template scaffolding: the library model scans arbitrary folders through the OS file
  picker (security-scoped bookmarks) and the UI assumes a desktop layout and a resizable
  window, so Android scoped storage, the iOS document picker and the browser would each
  need a separate data layer rather than a port. This only drops untested surface; the
  macOS app is untouched. `flutter create --platforms=<name> .` regenerates a platform
  folder if that decision ever changes, and `README.md` / `docs/Architecture.md` now
  state the supported platforms explicitly.

### Fixed
- The Dock menu's "Show Window" item is localized again. It was built with a
  hard-coded English title while every other menu item goes through
  `NSLocalizedString`, so the Chinese build showed `Show Window` in the Dock's
  right-click menu. It now uses the new `menu.showWindow` key in both
  `en.lproj` and `zh-Hans.lproj`. See `docs/I18n.md`
- Launching the app from the Dock no longer leaves it in the background when the
  previous session was quit with the window closed. Only the "already running, click
  the Dock icon" path (reopen) activated the app; a cold launch had no activation call
  at all and relied on the system, which does not bring such an app forward — the
  window from the nib appeared at the right size but was not the key window, so
  typing stayed in whatever app was in front. `applicationDidFinishLaunching` now
  schedules the same `showMainWindow()` call on the main queue; placing it after
  `super.applicationDidFinishLaunching` does nothing, because AppKit's launch
  notification runs a nested run loop that does not return promptly. See
  `docs/Pitfalls.md` B11
- The main window now persists its own size and position instead of relying on
  macOS window state restoration. That mechanism only restored windows that were
  still open when the app quit — closing the window (⌘W) and quitting from the Dock
  reset the next launch to the 800×600 default — and whatever it did restore was
  clamped to `contentMinSize`, so a saved frame below 640×520 (for example one left
  by a build that predates the minimum) came back as exactly 640×520. The window is
  now non-restorable, writes `[x, y, w, h]` to `UserDefaults` when a move/resize
  ends (coalesced), when the window closes, when the app resigns active and on
  terminate, and validates the saved frame on launch: below the minimum or off every
  screen falls back to a centred 800×600 rather than being clamped. See
  `docs/Pitfalls.md` B10
- Hi-Res ALAC (Apple Lossless) files now report their real sample rate. The `alac`
  sample entry stores the rate as a 16.16 fixed-point value, which cannot hold more
  than 65535 Hz, so 88.2 kHz and 96 kHz files stored half the rate there and the
  song info card showed 44100/48000 Hz. The parser now reads the exact value from
  the codec's magic cookie, which also fills `bitrate` (previously always null for
  ALAC). Files already in the library keep the old value until a rescan — use
  Settings › force rescan to refresh them

## [0.4.1] - 2026-10-27

### Added
- The album art on the now-playing info card is clickable and opens the album
  (only when the song carries an album), with a subtle hover zoom on desktop
- Hover tooltips on the icon-only entries of the left navigation rail. The rail
  only shows the label of the selected tab, so the other four entries relied on
  icon recognition alone. The selected entry is skipped (its label is already
  visible), and the tooltips are excluded from semantics because the rail
  destinations already expose their labels to screen readers

### Changed
- The now-playing info card sizes its cover from both the window width and
  height: it shrinks smoothly as the window gets shorter, but never below the
  original 380px floor, and switches to the horizontal layout once a vertical card
  would need more than its share of the height (548px of card content). The
  width-driven size is uncapped, so normal and large windows keep their previous
  cover size, and the horizontal cover is height-clamped too. Every size is floored
  to whole logical pixels, and the layout constants now live in one shared
  resolver instead of being duplicated by the player page
- Settings rows now share one `OptionRow` component
  (`lib/features/settings/widgets/option_row.dart`) with a fixed 72px height,
  Material 3 `ListTile` padding (16 start / 24 end), automatically tinted leading
  icons and a right-aligned trailing slot that can shrink to fit. The theme-mode,
  accent-colour, lyric-size, effect-strength, slide-alignment and distance-blur
  rows use it, so their segmented buttons line up with the switch and chevron
  rows instead of sitting 8px further right

### Changed
- The now-playing page now grows out of the 64px mini bar instead of sliding in as a
  whole page. One continuous `easeInOutCubic` reveal drives a bottom-up clip (the
  page is laid out full-height and never re-flows), while the app bar and body lift
  240px into place and the mini bar's control strip grows into the player's bottom
  band. During the transition the surface is a card: interpolated 16px top corners,
  a three-line 0-blur shadow, a 1px `outlineVariant` hairline on the top edge and a
  0.97 → 1 bottom-anchored scale; all four disappear by the time the card reaches the
  window top, so the settled page is pixel-identical to before. The bottom band's
  height is measured at runtime (wide/narrow layouts differ by 20px) instead of being
  assumed, and the collapse chevron only flips during the last 20% of the progress,
  where the app bar is actually visible
- Leaving the now-playing page for the artist, album or lyrics settings page is now
  two-phase: the card retracts into the mini bar first, then the target page slides
  in. The previous `pushAndRemoveUntil` removed the player on the first frame, so the
  shell showed through while the new page was still sliding (a visible flash). The
  player is popped, the target is pushed only after it is gone, and any page left
  underneath is replaced so the stack stays flat
- The lyrics settings page is reached from the player the same way as artist/album
  (the player route is replaced) and the shell switches to Settings, so going back
  lands on the settings tab. Navigation to it no longer stacks on top of the player,
  which left the player in a broken mid-transition state on return

### Fixed
- The lyrics scrollbar no longer flashes on every line change during playback.
  On desktop it is now shown only while the pointer is over the lyrics area,
  keeps its theme colors and drag support, and stays invisible during the
  programmatic follow scroll
- Segmented-button rows in Settings › Appearance and in the lyrics settings page
  were 8px right of every other row: their hand-rolled padding was 16/16 while
  Material 3 `ListTile` uses 16/24. Settings rows also had a 1px height mismatch
  (71 vs 72)
- The Settings › General › Language row is clickable across the whole row now;
  its popup menu used to open only from the small arrow on the right
- The Settings › cover-cache “Clear” action now carries a hairline outline
  (`outlineVariant`) so it reads as a button instead of plain text
- The theme-mode segmented button no longer shrinks its labels: it used to be
  capped at 360px while the English labels need ~450px, so `FittedBox` scaled the
  whole control (font included) to about 0.8. Settings rows now give the trailing
  control its natural width first and only shrink it when the text column would
  drop below 160px

## [0.4.0] - 2026-10-24

### Added
- Localization infrastructure for English and Simplified Chinese. `flutter gen-l10n`
  generates `AppLocalizations` from `lib/l10n/app_en.arb` (template) and `app_zh.arb`;
  `MaterialApp` now installs the localization delegates and resolves an explicit
  in-app language or the system language. Non-Chinese systems fall back to English.
  A new Settings › General › Language row persists the choice in `settings.json`
  (`system` / `en` / `zh`, unknown values fall back to `system`), and the lyrics
  translation subline now follows the in-app language instead of the platform locale.
  All existing UI copy is migrated to the ARB files — see `docs/I18n.md`.
  The macOS native menu still follows the system language; syncing it with the
  in-app choice is tracked in `docs/TODO.md`
- A guard test fails when a CJK string literal appears under `lib/` outside
  `lib/l10n/`, so new hardcoded UI copy cannot slip back in

### Changed
- Shell navigation, the startup error page, the mini player, playback controls,
  search/empty states, song rows and the song info card now follow the app
  language
- The settings, lyrics settings, about and log pages now follow the app language,
  including theme-mode and accent-color labels. Core enums no longer carry
  hardcoded labels; display text lives in `lib/l10n/enum_labels.dart`. English
  segmented buttons shrink instead of overflowing fixed-height rows
- The library, album and artist pages now follow the app language, including
  sort-order labels and scan summaries. Counts use ICU plurals, and the scan
  summary joins fragments with the locale's list separator
- Playlists, favorites, M3U import/export dialogs, the playlist picker, the
  add-songs sheet and the shared song menu now follow the app language.
  Import/export results and selected-song counts use ICU plurals
- The player page, queue, lyrics view and sleep-timer control now follow the app
  language. Service messages are semantic (`PlaybackFailure`, `SleepTimerNotice`)
  and localized at the presentation layer, so HUD and notification text also
  change as soon as the in-app language changes

## [0.2.8] - 2026-10-22

### Added
- Desktop back navigation from the mouse's back button, the hardware browser-back
  key, and ⌘`[`. All three land in one handler that pops the top route, so
  dialogs, popup menus and bottom sheets count as one step too; at the shell
  nothing happens (no tab switch, no quit). Forward is deliberately not
  implemented — a popped route cannot be re-pushed, so "forward" would need a
  page-factory history the navigator does not keep. ⌘←/⌘→ are left alone because
  the macOS menu uses them for previous/next track. Remapping tools that post a
  synthetic swipe gesture instead of a button or a shortcut
  (`SensibleSideButtons`) are out of scope: Flutter's embedder never turns that
  gesture into a Dart event, and reaching it would mean a native monitor in the
  runner (see `Pitfalls.md` B9) — turn such a tool off, or make it send ⌘`[`

### Fixed
- Track changes no longer leave the previous song's lyrics under the new title
  or replay the old line scroll. The lyric view clears immediately, shows a
  loading state, and only loads the new document after
  `PlayerService.loadedSongNotifier` reports that the new track is in the
  engine. Async reads are generation-guarded, so a late result from a rapid
  switch cannot overwrite the current song
- Toggling translation now reparses the current document without resetting the
  playback position
- Returning from the background no longer leaves the previous song's lyrics
  visible under the new track. `LyricsViewModel` now reconciles the document
  owner against `PlayerService.currentSong` on resume, reloads when the
  background missed a track change or left a load half-finished, and
  reattaches the progress source when needed
- `LyricsView` rebuilds on resume and keys `LyricView` by the current document,
  so a view session created before backgrounding cannot be reused for the new
  song

## [0.2.7] - 2026-10-22

### Added
- The about page shows the app artwork instead of a generic note glyph. The
  artwork ships in two variants because one logo cannot serve both surfaces: a
  dark-glyph set disappears on the dark theme, and a white-glyph set disappears
  on the light one. The variant is picked from `Theme.brightness` at build time,
  so switching the theme swaps the image with no reload
- Right-click (secondary click) context menus on the desktop surfaces that carry
  a set of actions. Which menu opens is decided by the control, not by the right
  click, so the two agree: a row that already has a three-dot button opens *that*
  menu (same position, same animation — the button's own `showButtonMenu()`), so
  the five song-list call sites needed no change; row-shaped entries without a
  button (queue rows, artist rows, the "favourites" bar in the playlists page)
  use the standard popup menu anchored on the row's trailing slot, i.e. exactly
  where a three-dot button would be; grid cards (album, playlist) use the
  container-transform menu they already have for their three-dot and long press.
  Entries do not repeat what a plain click already does — a row click plays or
  opens, so the new menus hold only the *other* actions (queue rows get "remove
  from queue", artist rows get "play all", the album card gets "play all / add to
  queue"). Right-clicking is turned off while a list is in reorder or
  multi-select mode, since the row gestures there are already drag and check
- Lyrics follow playback through `flutter_lyric`'s frame-sampled
  `LyricProgressSource` instead of the ~200 ms position stream.
  `LyricsViewModel` binds a `PlayerLyricProgressSource` and drops its own
  `setPosition` calls, so word-level highlight and line motion update on every
  display frame; `PlayerService.isAdvancing` tells real playback apart from the
  load window so a stale position is never sampled as progress
- Word-timed QRC/YRC lyrics are no longer flattened into one static line. Any
  text the LRC bilingual splitter does not own is handed to
  `LyricDocument.parse`, which auto-detects the format; LRC keeps the existing
  main/translation split, and blank timestamp entries survive so interlude
  countdowns have something to anchor on
- Settings › Appearance › Lyrics display opens a dedicated page. On wide
  windows a live looped preview sits on the left and the controls scroll on the
  right; narrow windows keep the controls only. The preview runs its own
  controller and a ticker-driven progress source, and both it and the player
  build their `LyricPreset` from one shared function, so font/translation
  changes cannot look different from playback
- Lyrics text effects: Word Pop pops each sung character upward and holds it
  for the rest of the line. A two-step strength preset (默认 / 强) scales the
  lift only (3.5 / 5 px) and keeps a fixed 900 ms rise; plain
  LRC simulates word timing so the effect works without QRC/YRC data. The live
  preview and the player share the same preset
- Word highlight fill can be switched off independently of Word Pop. With it
  off, the character sweep disappears while the lift still works; with it on,
  plain LRC simulates word timing so the fill sweeps per character
- Line transitions are selectable: classic, a single soft scale-up-and-settle
  (no spring oscillation), slide or none. The choice goes through the same
  shared preset as the player and the live preview, so the page shows the real
  motion instead of a stand-in. Slide exposes a left/right alignment: the text
  anchors to that edge and enters from the same side. Slide mode uses a 44 px
  horizontal inset (default 20 + the 24 px inactive offset), so the
  permanently shifted inactive rows keep a readable 20 px margin instead of
  being clipped at the viewport edge
- Line motion: an optional "row wave" uses the Apple Music recipe (35 ms row
  stagger, 140 ms cap, 600 ms / 12 px wave, 64 px lag limit). It moves whole
  rows, independent of the per-character lift, and is off by default
- Distance blur is optional (off / light 2σ / standard 4σ, one extra offscreen
  blur layer per visible row) and stays crisp while browsing. Off by default;
  the settings row notes the per-row layer cost
- Countdown dots can now be switched off; the default stays on to match 4.1.
  Interludes still need a blank timestamp in plain LRC, and the row says so
- The playing page's lyric toolbar has a settings button next to translation
  and text size. It opens the same Lyrics display page; returning re-syncs the
  player's UI state and applies the changes immediately

### Changed
- Settings › Appearance now lists theme mode and accent colour before the
  lyrics display entry and the bar-fill switch, so the theme controls come
  first
- Lyric text size tiers are one step larger: 小 / 中 / 大 now map to
  1.0 / 1.25 / 1.5, and the old 大 is the new default 中
- Seeking while paused notifies the player's listeners explicitly, so
  frame-sampled consumers such as lyrics show the new position immediately
  instead of waiting for playback to resume
- The grid-card menus (album card, playlist card — three-dot, long press and
  right click alike) grow open in 240ms instead of 320ms and close in 180ms
  instead of 220ms. "The card unfolds into its options" does not need to take
  that long; at 320ms it read as slow next to the plain popup menus. The scope is
  `showCardMenu`, so the sleep-timer menu, which also uses the container
  transform, keeps the default timing it was tuned with
- Popup menus across the app ease out (`Curves.easeOutCubic`) instead of moving
  linearly. The framework's choreography spends the last third of its 300ms on
  the last few percent of the animated value, so a linear curve made the panel
  look settled while items were still trickling in. Keeping the framework's
  300ms, the last item now arrives at roughly 156ms instead of 267ms
- The sleep-timer menu grows out of its button instead of sliding up from the
  window edge. `PopupMenuRoute` recomputes its position every frame from the
  *current* panel size, so a menu taller than the space below the button gets
  its bottom edge pinned to the window and slides up from below — which the
  player-bar button at the very bottom of the window always hits. Position,
  size, corner radius and colour are now interpolated from the button, and the
  panel is positioned once and revealed by its own clip
- The playlist card menu grows up from the card's bottom edge instead of
  morphing from the whole card. The card (≈229 tall) and the panel (208 tall)
  are nearly the same size, so morphing from the card read as a shrink — the
  only visible movement was the bottom edge coming up. Starting from a 12px
  strip pinned to the card's bottom edge reads as filling upward, and leaves the
  top of the card (its cover) visible. The three-dot button and the long press
  share it, anchored on the card, and the panel is exactly as wide as the card;
  its row layout and size rules live in a shared `morph_menu.dart`, which the
  sleep timer uses as well
- Check slots in the morph menus are per row now. Entries that cannot be checked
  start at the panel padding instead of being indented for a check mark they
  would never show, so the sleep timer's preset rows and its "cancel" row no
  longer shift when a mode gets selected — and the playlist card, which has
  nothing checkable, has no dead space left of its labels. Panel width is
  measured per group (plain rows vs checkable rows), so the indent cannot push a
  long label into an ellipsis
- The in-app sleep-timer menu offers five presets (15/30/45/60/90) instead of
  seven. Its panel has a fixed height, and seven presets plus an active "cancel"
  row came to 512px — taller than the smallest window allows, so it had to
  scroll. The macOS menu-bar entry keeps 5/10, since a menu has no height limit

### Fixed
- The mini player bar now stays hidden for the whole player route stack.
  Opening Lyrics display above the player used to make the bar reappear, and
  tapping it pushed another player page; visibility now tracks whether any
  `PlayerPage` remains in the stack instead of only looking at the top route
- Morph menus that grow upward no longer slide under the traffic lights. The
  geometry kept only an 8px margin from the top of the window, but on macOS the
  titlebar is transparent and the Flutter view spans the whole window, so those
  first 52px are exactly where the traffic lights are drawn. Any panel that did
  not fit above its anchor had its top edge clamped to y=8 — the sleep-timer
  menu did it as soon as a timer was active. The top edge now stops below
  `layoutConfig.menuTopInset` (52 on macOS, 0 elsewhere) and the panel scrolls
  internally instead
- Pausing right after picking a song no longer leaves audio playing while the UI,
  the menu title and the macOS Now Playing rate all say "paused". The load window
  (`setSourceDeviceFile` + `getDuration`) is a real await, so the resume after it
  now re-checks the play intent instead of starting unconditionally
- The sleep timer can be cancelled during its five-second fade-out. The state used
  to be cleared the moment the countdown hit zero and only then begin fading, so
  the "cancel" entry vanished from both the player-bar menu and the native menu,
  and a play request in that window was undone by the fade-out's own trailing
  pause. The state now stays active behind a `fading` flag until the fade really
  ends, cancelling restores the volume immediately, and a new play request aborts
  the fade instead of fighting it
- The sleep-timer countdown measures against a deadline instead of subtracting one
  tick per tick, so a throttled timer or a sleeping machine no longer stretches
  "30 minutes" into an arbitrary wait. The "paused" notice is also posted only
  once playback actually stopped, not the moment the fade begins
- Media keys survive a native registration failure: `MediaControlService.setup` is
  wrapped in a try/catch like the menu and notification channels, so a startup
  race reports "media keys unavailable" instead of ending on the error page
- A failed menu-state push no longer caches its snapshot, so enabling, titles and
  checkmarks are retried on the next push instead of silently staying at the
  native defaults
- Notification album-art copies are reused when the source has not changed, and
  copies older than a week are cleaned up with the next copy. The throwaway copies
  directory used to grow with the library and re-copied whole covers on every
  track change
- Restoring the window from a notification that fails now logs a warning instead
  of swallowing the error, and the "stop" HUD reads "已停止 · 保留队列" to match
  what `stopPlayback` does (queue and current track kept)
- The sleep-timer menu no longer overflows on its cancel row. The container
  transform has to know the panel size before it opens, so the width was fixed
  at 228px, which a 90-minute timer ("取消定时（1:30:00）") is too wide for. The
  width is now measured from the widest row with the text scaler applied and
  clamped. The player-bar button label gets the same treatment: in the
  end-of-queue mode it reads "播完当前播放列表", the widest thing that 128px slot
  ever shows. Both now ellipsize instead of overflowing

## [0.2.6] - 2026-09-21

### Added
- Track-change notifications: with the window closed or the app in the
  background, a new track posts a desktop banner with its album art, the title
  and "artist · album". Nothing is posted while the app is in front - the player
  bar and the player page already show what is playing there
- The banner carries a "Next" action that skips the track in the background
  without bringing the window forward; the notification for the new track then
  replaces it in place. Clicking the banner restores the window and opens the
  player page, including when the window had been closed
- Settings → Playback: "show a system notification when the track changes", on
  by default. Switching it on asks for the notification permission right away,
  and when that is denied a hint offers a shortcut to the system settings

### Fixed
- Track notifications no longer consume the album-art cache. macOS moves any
  attachment that is not inside the app bundle into its own store, and the covers
  live in the app container, so passing a cached cover straight to the plugin
  deleted it from under the app. The notification now gets a throwaway copy under
  `Documents/notif_attachments`, and the sandbox temp directory is avoided
  because the system cannot read files back out of it
- Settings → Appearance drew the leading icons of the "theme mode" and "accent
  color" rows in the plain black/white fallback of `ThemeData.iconTheme`: those
  two rows are hand-built instead of a `ListTile` (one carries the segmented
  button, the other the inline swatch strip), so they never received the
  `onSurfaceVariant` tint every neighbouring row inherits and read almost black
  in the light theme and one shade too bright in the dark one. Both now match
  the leading icons above and below them
- Keyboard focus no longer traps the app once `Tab` has moved it. Flutter disables
  its own Escape handling on a plain page route, and a mouse click never moves nor
  drops the focus, so the focus ring stayed on screen and `Space` kept activating
  that (sometimes invisible) button. `Escape` now drops the keyboard focus, and so
  does clicking empty space. The Escape handler is registered as a late key handler,
  which only runs when nothing else wanted the key, so dialogs, popup menus and the
  search field keep their own Escape behaviour
- `Space` is no longer swallowed by the native play/pause item while a widget holds
  the keyboard focus: the menu state now reports "a widget is focused" and that item
  steps aside, so `Space` activates the focused widget exactly like `Enter` does.
  With nothing focused `Space` is still play/pause. While a widget holds focus the
  item is greyed out, same as it already was during text editing
- The `⌘.` stop shortcut no longer triggers on `⌘⇧.` / `⌘⌥.`, and it no longer
  reports a stop when nothing is playing: the fallback now respects the same
  "there is a track" gate as the menu item
- The menu state no longer walks the widget tree on every ~200ms playback tick: the
  "is text editing" / "is a widget focused" answers are computed once when the focus
  changes and cached
- Startup no longer force-casts the window's content view controller. A change in the
  window structure there would have crashed during launch, before the Flutter startup
  error page could appear; the app now comes up without the native menu / sandbox
  channels instead and says so on the console
- Scanning no longer leaves background workers behind when a metadata batch has to
  abort part-way (for example when a worker fails to start): the worker handles are
  now kept and shut down as soon as the batch finishes or throws

## [0.2.5] - 2026-09-20

### Added
- Sleep timer, reachable from the timer button on the left of the player bar and
  from the macOS Playback menu: 5/10/15/30/45/60/90 minutes, "end of current
  track", "end of playlist" and cancel. The remaining time sits next to the icon;
  the timer is session-only and is not persisted across restarts
- Sleep timer expiry fades the volume out over 5s and then pauses, so playback
  stops mid-track without a click. The fade runs at engine level, so the volume
  slider and the persisted volume never move; any new playback aborts it
- Settings → Playback: a switch for "finish the current track first". With it on,
  a countdown that expires while something is playing waits for that track to end
  instead of stopping right away (it still stops immediately when paused)
- macOS Help menu: "About This App" opens the in-app Settings → About page; the
  standard system About panel stays in the App menu

### Changed
- The audio engine reports `onPlayerComplete` even while single-repeat is on, and
  deciding whether that means "the track finished" is `PlayerService`'s job again.
  That is what lets "end of current track" work with repeat-one enabled
- Sleep-timer actions from the menu bar go through `PlaybackFeedbackService` like
  the other external actions: they report through the HUD on every page except
  the player page, where the button itself changes state

### Fixed
- Sleep-timer button: the hover highlight is a circle (a pill once the countdown
  appears) instead of a square - child-mode `PopupMenuButton` wraps its child in
  a bare `InkWell`, which needs an explicit `borderRadius`

## [0.2.4] - 2026-09-18

### Added
- Feedback for actions that have no visible control: volume, track skips, play/pause
  and stop coming from the macOS menu or the media keys now report what happened. The
  HUD sits bottom-centre, above the SnackBar, for 1.2s, and repeated presses update it
  in place instead of queueing up
- Control pulse: those same shortcuts light up the matching button on the player page
  and in the now-playing bar for 180ms, so the controls mirror the action

### Changed
- Menu and media-control actions now go through one `PlaybackFeedbackService`, so both
  entry points share the same copy; at the end of the queue the HUD says "已是最后一首"
  (and "已是第一首" when going back) instead of silently doing nothing
- The HUD stays off on the player page: the volume slider, info card and controls
  already show that state there

### Fixed
- Song lists: the "now playing" highlight is now identical in every list. Only the library
  passed `isPlaying`, so the dimmed cover with the equalizer appeared there alone while the
  other lists kept the corner note badge and a pause glyph even while playing; and none of
  them rebuilt on play/pause because they subscribed to track changes alone
- Song lists: a stray `isPlaying` can no longer light up a row that is not the current track
- Artist detail: song list padding brought in line with the other lists (was 24/0/8/16), so the
  selected-row highlight is no longer a different width there
- Song rows: the play-state icon sits 12px from the duration text instead of 8, which read as
  one blob
- Volume: changes made with the menu shortcuts now surface the new value for 1.2s, the same
  way dragging the slider does (a held key restarts that timer instead of flickering)

## [0.2.3] - 2026-09-17

### Added
- Settings: "clear cache" now really deletes unreferenced cover files and reports how
  many were removed (previously a placeholder)

### Changed
- Replace `just_audio` with `audioplayers`, behind a new single-track `AudioEngine`
  abstraction: queue sequencing, shuffle order, repeat modes and auto-skip now live
  in `PlayerService` (no engine-side queue mirror)
- Pin `audio_metadata_reader` to the commit hash of the `feat/album-artist` fork
  instead of the branch name, so builds are reproducible
- macOS menu channel renamed from `flutter_music/menu` to `com.jerryc.txvziwm/menu`
- Remove the dead `setTopBarHeight` bridge (Dart call + Swift handler stub): traffic
  lights have been positioned natively by the unified toolbar since 2026-08-10

### Fixed
- List rows without ID3 tags (no artist/album) no longer sit 8px too high: `SongTile`
  and `ListItemTile` pin `ListTile.minTileHeight` to the 72 row extent used by the
  surrounding lists, instead of letting ListTile center the content in its default
  56-tall single-line box
- Player: a failed track no longer auto-skips twice (one underlying failure is reported
  through two channels by the engine), and the skip chain now keeps playing after
  reaching a playable file
- Player page: queue scroll offset is only restored when it belongs to the current
  queue; auto-scroll waits until the list has content dimensions
- Lyrics: two-pass bilingual split no longer mis-splits lines that only repeat a single
  distinct timestamp
- Library: favorite state in list menus stays in sync with the player
- Settings: writes are serialized and atomic (temp file + rename); a corrupt settings
  file is renamed to `.corrupt` and replaced with defaults instead of bricking startup
- Settings page: reload the cached-size row when the tab becomes visible again
- Watcher: events emitted while suspended no longer re-upsert files deleted meanwhile
- Scan: root-scoped purge no longer marks files outside the scanned root as missing;
  the `LIKE` pre-filter no longer treats `_` / `%` in paths as wildcards
- Playback: generation-guarded track loads so a stale load cannot overwrite the
  current one
- Media controls: per-second elapsed updates fall back to a full metadata push when
  the native side does not support them
- Player: seek slider keeps its preview position while dragging and only seeks on
  release; the now-playing bar rebuilds only on track/state changes

## [0.2.2] - 2026-09-08

### Added
- Accent color presets, including a follow-system option, and deeper monochrome grey
  layering
- Song menus: "Play Next" and "Add to Queue"; the "more" menu is built at open time
- Queue: auto-locate the currently playing track when the queue page opens
- Settings: "force rescan" action for the music library
- Lyrics: multi-timestamp lines with time-based two-pass bilingual matching
- Playlist detail: sort songs by pinyin sort key; "Play all" is disabled when the list
  is empty, and the Favorites entry stays visible when there are no playlists
- Settings / About: read the app version from `pubspec.yaml` via `package_info_plus`

### Changed
- Promote `LyricsViewModel` to a `ServiceLocator`-resident service
- Wait for data before running playlist export / import actions
- Drop queue actions from the now-playing card menu and rename the play-next label

### Fixed
- Scan: purge gone ghosts on force scan and scope a rescan to the scanned roots
- Folder watcher: debounce batch events, suspend during scans, refresh live
- Detail queries: exclude unavailable songs from artist / album detail
- Startup: initialize the binding inside `runZonedGuarded` to avoid a zone mismatch
  warning

## [0.2.0] - 2026-09-03

### Added
- macOS native menu bar (localized, with playback & file actions), blocking the
  titlebar double-click zoom over detail top bar buttons
- Now-playing bar playback progress fill, with a switch under Settings → Appearance

### Changed
- Cache per-page search / filter results (`QueryFilterCache`) instead of re-filtering
  on every rebuild
- Artist detail: fetch albums by id set instead of loading the whole album table
- Add `RepaintBoundary` around lyrics, the playing card and cover grids; narrow widget
  subscriptions so playback ticks no longer rebuild whole pages

### Fixed
- macOS: `Cmd+.` stops playback via keyCode + menu delegation, `Esc` exits search

## [0.1.0] - 2026-08-02

### Added
- In-page search on feature pages (library / albums / artists / playlists)
- Persist playback state and resume position across restarts
- Keep shell tabs alive (state / scroll / search preserved per tab)
- Deduplicate player notifications (`currentSongNotifier` / `playingNotifier`)
- Revamp now-playing page for wide & narrow modes
- Persist album year; polish list spacing and menus
- Scan-completion logging and hardened file logger
- Structured error handling, logging, and log viewer page
- Lyrics rendering via `flutter_lyric`, with bilingual translation and adjustable text size
- Complete settings page (theme, resume, cover cache, about)
- macOS unified toolbar with natively centered traffic lights (green button = zoom/maximize)
- macOS: restore main window after closing to background (Dock menu / reopen)
- Global mini-player bar; player expands from bottom; queue auto-scroll
- Group multi-disc album tracks by disc
- Merge same-named albums from multi-artist songs
- M3U8 import / export
- Keep playback queue in sync with library changes (prune on removal / missing files)
- Responsive adaptive grid and ink-clipped scrollables

### Changed
- Upgrade to `just_audio` 0.10.6 and migrate to its new playlist API
- Migrate to `file_picker` 12 and refresh the dependency set
- Extract shared list components (`SongTile` / `CoverCard` / `DetailHeader`) and unify row layouts
- macOS traffic-light page avoidance & unified top bars (page toolbars / detail top bar)
- Player page redesign: unified `SongInfoCard` and full-width bottom `PlayerBar` (progress + controls + volume slider); wide-mode breakpoint 760 → 1000
- Replace `Card` elevation shadows with a cheap 3-line drop shadow (`CardSurface`, `blurRadius: 0`) to avoid Impeller SDF shadow raster cost on weak GPUs (esp. Intel macOS)
- Persist player UI state; fix queue locate & theme issues

### Fixed
- Keep search collapse timer alive under frequent parent rebuilds
- Crash when long-pressing a playlist card
- Sync playback state with `just_audio` engine
- Prevent duplicate `PlayerService` listener registration
- Restore macOS sandbox access at startup and surface failures (re-authorize banner)
- Auto-load library once `ServiceLocator` is ready
- Lazy-load audio sequence to fix playback after restart; make cached play queue usable after restart
- Clean up orphaned albums / artists when removing a music folder
- Skip file logging in debug mode
- Fix scan-to-DB sync, cover art, and scan efficiency
- Return to first song when the queue ends without auto-playing
- Unbind song-info width from album cover

## [0.0.1] - 2026-06-28

### Added
- macOS system media controls (MPRemoteCommandCenter / MPNowPlayingInfoCenter, album art via file path)
- Playlists: browse / detail / favorites / add songs / drag-to-reorder / rename / delete
- Database schema v4: new `Playlists` / `PlaylistSongs` tables; sort keys (pinyin + Japanese kana) for albums / artists / songs
- Library uses shared `SongTile` and adds a sort menu (title / date added / play count / year)
- Play queue UI with JSON persistence (queue restored on restart)
- Player architecture refactor: split into `PlayQueue` (data layer) and `PlayerService` (playback layer)
- Queue management: add / remove / play next / move / clear / jump
- Rebrand project identity and update copyright
- Albums & Artists pages with album-art deduplication
- Extract album art and associate `.lrc` lyric files during scan
- Audio playback via `just_audio`
- Audio file scanning, metadata parsing, and folder watching
- SQLite database layer (drift) and settings service
- Reorganize into a feature-oriented architecture; folder picker and player navigation
- Initial project setup

### Fixed
- Remove `sqlite3_flutter_libs` to fix a startup crash caused by double-loading sqlite
