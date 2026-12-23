# Changelog

## 0.4.0

Every morph can now be closed with a gesture, morphs can be nested, and a long list of edge cases is fixed.

### New

- **Swipe back on every morph.** `OpenContainer` and `MorphTile` now close with the iOS and macOS edge swipe, like
  `MorphPage` already did. Choose what it does with the new `swipeBack`: `MorphSwipeBack.morph` (the default), `.slide`,
  or the new `.none` to turn it off.
- **Android predictive back** previews the closing morph on `OpenContainer`, `MorphTile` and `MorphPage`.
- Letting go of a swipe now hands the finger's speed to a spring, instead of always playing the same 350 ms curve.
- **Nested morphs.** Several morph routes can be open at once. `OpenContainer.activeProgress` is the highest progress of
  the open routes, and each `MorphRecede` follows only the routes opened after it was built.
- `curve` and `reverseCurve` on `OpenContainer`, `MorphTile` and `MorphPage`.
- `peakCornerRadius` on the same three widgets keeps the card rounded in the middle of the morph. On `MorphRecede` it
  rounds the corners of the screen as it steps back.
- `MorphTile` can be focused and opened from a keyboard, shows a click cursor, and tints on hover and keyboard focus.
- `OpenContainerState.isOpen` tells whether the container's route is still on screen, including while it closes.
- Screen readers now treat an opened morph as a new screen, and a tappable `OpenContainer` as a button.

### Changed

- Needs Flutter 3.47 and Dart 3.13. Flutter has deprecated `package:flutter/material.dart` and `cupertino.dart`, so the
  package now uses `material_ui` and `cupertino_ui`. It works in apps on either the old or the new libraries.
- The edge swipe is on by default. If a screen has its own horizontal gesture at the left edge, pass
  `swipeBack: MorphSwipeBack.none`.
- `middleColor` defaults to `openColor` instead of the theme's canvas colour.
- Cleaner cross-fades. The tile's content is gone before the page is readable, so the two no longer show through each
  other, and closing a `fadeThrough` morph no longer passes through a long blank frame.
- An opened page without its own `Material` takes its default text and icon style from where the tile sits.

### Fixed

- Calling the `close` action while another screen covers the container closed that other screen. It now closes the
  container itself, and calling it again after the container has closed does nothing.
- Opening the same container twice in a row crashed with a duplicate `GlobalKey`.
- Closing a morph opened from inside another morph reset `activeProgress` to 0 while the first was still open.
- A tile inside a local `Theme`, `DefaultTextStyle`, `IconTheme` or `MediaQuery` changed its look the moment it was tapped.
- A tile could stay blank if its route was removed while still opening.
- "setState() called when widget tree was locked" with a `MorphRecede` above the navigator.
- Closing a morph before its first frame crashed.
- The border of a tile turned dark grey during the morph when only one end had a border.
- A tile with a border jumped by a pixel or two as the morph started and landed.
- A coloured `scrimColor` passed through grey as it faded in.
- Closing onto a list item that is kept alive but not painted no longer aims at an empty rectangle.
- `MorphPage` no longer grows out of a `MorphSource` in a hidden tab, scrolled off screen, or already in use by another
  open page. It uses the platform transition instead.
- `MorphRecede` no longer shrinks a tab because a morph is open in another tab.
- Closing a page that shows a bottom sheet closes the page too, and keeps the return value.
- In apps on `material_ui`, a tile with an `InkWell` or `ListTile` no longer throws "No Material widget found" during the
  morph.

### Other

- A fully open, square-cornered page is no longer clipped every frame.
- Example rebuilt as a small wallet: nested morphs, go_router pages, a live tuning panel, dark mode.
- CI runs with read-only permissions and pinned actions.

## 0.3.0

- New `MorphPage.swipeBack`. `MorphSwipeBack.morph` (the default) is unchanged.
  `MorphSwipeBack.slide` makes the iOS and macOS edge swipe look like the native back swipe:
  the page slides away full size under the finger, the screen below parallaxes in with the
  `MorphSource` visible, and `OpenContainer.activeProgress` is 0 while it slides. A button
  or programmatic pop still plays the closing morph.
- Fix: popping a `MorphPage` from code while an edge swipe was still moving could leave the
  page stuck half closed.

## 0.2.0

- New `MorphPage` and `MorphSource`: open a screen as a container morph from a `Page`-based
  router such as go_router. The page and the source widget are linked by an equal `tag`.
  With no matching source on screen (deep link, state restoration) the page opens with the
  platform's normal transition.
- `MorphSource` paints only its child at rest; its `closedColor`, `closedShape` and
  `closedShadows` describe the small end of the card while it is in flight. `closedColor`
  defaults to the page's `openColor` (the card is opaque all the way) and `closedShape`
  defaults to a pill whose corner radius shrinks steadily as the card grows.
- `MorphPage` fades the closed copy, the page and the card colour by the card's size, not by
  time, so opening, closing and dragging look the same at the same size. It has no
  `transitionType` or `middleColor`.
- On iOS and macOS, `MorphPage` supports an edge swipe back (chosen by `defaultTargetPlatform`): the morph follows the finger,
  then pops or returns on release. It is off on other platforms and under `PopScope(canPop: false)`.
- `OpenContainer`, `MorphTile` and `MorphRecede` behave as before. Internally the close
  measurement now uses the route's own navigator, which is the same navigator it was pushed to.

## 0.1.3

- Package archive shrinks from ~2 MB to ~18 KB: `demo.gif`/`demo.mov` (the README
  already embeds the GIF by URL) and repo tooling (`AGENTS.md`, `CLAUDE.md`, `docs/`,
  `tool/`, `.github/`) no longer ship to pub.dev.
- `MorphTile`: the press scale now applies to the whole card (background, shape,
  shadow) instead of shrinking the content inside a full-size card.
- `MorphTile`: releasing a press no longer flashes grey — the tint fades by alpha
  instead of lerping toward transparent black.
- `MorphTile`: exposed to VoiceOver/TalkBack as a button.
- `OpenContainer`: the close morph now re-measures the tile on pop, so it lands on
  the tile's real position after a rotation, keyboard or list scroll while open
  (previously it aimed at the push-time rect and snapped up to ~150 pt at the end).
  `MorphRecede`'s own scale is still excluded from the measurement.
- `OpenContainer`: no longer allocates a `CurvedAnimation` (plus a status listener)
  every frame of the morph, and no longer rebuilds the open and closed screens every
  frame — ~2× less UI-thread build time per frame on device.
- `OpenContainer`: the fading closed copy ignores taps mid-morph; the tile's slot keeps
  its untransformed size while the route is open.
- `MorphRecede`: the receding body is a repaint boundary, so it re-composites instead
  of repainting each frame.
- Respect Reduce Motion: on iOS (`AccessibilityFeatures.reduceMotion`) and Android
  "Remove animations" (`MediaQuery.disableAnimations`), `OpenContainer`/`MorphTile`
  cross-fade instead of morphing, and 3D tilt, `MorphRecede` scale and the press scale
  are off. Scrim, blur, tint and durations are unchanged. No API change.
- Source formatted at 120 columns (`formatter.page_width`), enforced in CI.
- Example: four tiles that showcase every widget (`MorphTile` with tilt, `fadeThrough`,
  `OpenContainer` with a return value, a route pushed on top of a morph), and a layout
  that fits the largest accessibility text size and landscape.
- CI: format, analyze, tests and publish dry-run on every PR, plus the example's
  end-to-end suite on an iOS simulator.

## 0.1.2

- Restructured README header (centered title, tagline, and pub/platform/license badges).
- Tightened wording, added subtle section emojis, and split the long lead paragraph into a scannable feature list.
- Removed the invalid `publisher:` pubspec key (publisher attribution lives in pub.dev's admin UI, not pubspec).

## 0.1.1

- Set `publisher: hashstudios.dev` so the package is attributed to the verified publisher.
- Use absolute GitHub raw URL for the demo GIF so it renders on pub.dev.
- Update README install instructions to point at the published version.

## 0.1.0 — Initial release

First public-shaped cut. Extracted from a Flutter wallet app where the morph
shipped on the Send flow.

### `OpenContainer`

Vendored from [`package:animations`](https://github.com/flutter/packages/tree/main/packages/animations) (BSD-3) with the following modifications:

- **No more `Material`.** Replaced with `Container` + `ShapeDecoration` so we
  don't inherit the ink splash, default elevation paint, or `animationDuration`
  for color changes. Custom shadow tokens via `closedShadows` / `openShadows`.
- **Dropped** `closedElevation` / `openElevation` and the elevation tween.
- **Tunable scrim color.** `scrimColor` (default transparent) replaces the
  hard-coded `Colors.black54`.
- **Backdrop blur.** `closedBlurSigma` / `openBlurSigma` — the route inserts a
  `BackdropFilter` that lerps with the morph curve so the underlying screen
  progressively goes out of focus.
- **3D tilt.** `peakTiltY` / `peakTiltX` / `tiltPerspective` — iOS 26-style
  perspective rotation that peaks at the morph's midpoint (`sin(π·t)`) and
  is 0 at both endpoints.
- **`activeProgress`.** Static `ValueNotifier<double>` published every animation
  tick so widgets outside the route (the host shell) can react in lock-step.
- **`reverseTransitionDuration`.** Override for snappier closes than opens.
- **Pop fix.** `_takeMeasurements` no longer re-reads the source rect on pop —
  upstream walks through every transform on the underlying screen
  (`getTransformTo(navigator)`), which lands the close at a transformed rect
  if the host applies its own transform during the morph (e.g. via
  [`MorphRecede`]).

### `MorphTile`

Pressable wrapper around `OpenContainer`. Adds:

- Tap handling (so you don't have to wire `tappable: false` plumbing).
- Press feedback: subtle `AnimatedScale` (default 0.98) + optional tinted
  overlay color.
- `onTap` hook for haptics / analytics.

### `MorphRecede`

Scaffold-body wrapper that scales down (and optionally translates) as a morph
route opens, synced to `OpenContainer.activeProgress`. Pluggable progress
source via the `progress` parameter for custom integrations.

### Example

`example/` runs a minimal demo of `MorphTile` + `MorphRecede` against a
placeholder destination screen.
