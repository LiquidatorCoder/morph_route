<h1 align="center">Morph Route ✨</h1>

---

<p align="center"><strong>iOS 26-inspired container morph for Flutter.</strong></p>

<p align="center">
  Tap a card, watch it expand into a full screen — and the screen behind it blur, tint, and step back like it's making room. <code>morph_route</code> is a modified <code>OpenContainer</code> plus two helper widgets that wire all of this up for you.
</p>

<p align="center">
  <a href="https://pub.dev/packages/morph_route"><img src="https://img.shields.io/pub/v/morph_route.svg?label=pub&color=blue" alt="pub package" /></a>
  <img src="https://img.shields.io/badge/Platform-Flutter-02569B?logo=flutter&logoColor=white" alt="Platform Flutter" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-BSD--3-orange.svg" alt="License BSD-3" /></a>
</p>

What you get out of the box:

- 🌫 **Backdrop blur** on the underlying screen as the morph opens.
- 🎨 **Accent scrim** — a low-alpha brand color washed over the host UI for warmth.
- 🎲 **iOS 26-style 3D tilt** that peaks at the morph's midpoint and resolves flat on both ends.
- 📦 **Scaffold-level recede** so the host UI scales down in lock-step with the morph.
- 👆 **Closes under the finger** — edge swipe on iOS and macOS, predictive back on Android.
- 🪆 **Nested morphs** — open a morph from inside a morph.
- 🧭 **Works with go_router** through `MorphPage` and `MorphSource`.
- ♿ **Reduce Motion aware** — falls back to a cross-fade when the user asks for less motion.

<p align="center">
  <img src="https://raw.githubusercontent.com/LiquidatorCoder/morph_route/main/demo.gif" alt="morph_route demo" width="320" />
</p>

## 📦 Install

```yaml
dependencies:
  morph_route: ^0.4.0
```

Or `flutter pub add morph_route`. Needs Flutter 3.47 or newer; on an older Flutter, pub picks 0.3.0.

## 🚀 30-second quickstart

```dart
import 'package:material_ui/material_ui.dart'; // or package:flutter/material.dart
import 'package:morph_route/morph_route.dart';

class HomePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 1. Wrap your body so it scales down behind any active morph route.
      body: MorphRecede(
        child: Center(
          // 2. Use MorphTile in place of a regular button/card.
          child: MorphTile(
            transitionDuration: const Duration(milliseconds: 460),
            reverseTransitionDuration: const Duration(milliseconds: 340),
            closedColor: Colors.white,
            openColor: Colors.white,
            closedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            closedShadows: const [
              BoxShadow(blurRadius: 4, color: Colors.black12),
            ],
            // The premium bits:
            openBlurSigma: 12,
            scrimColor: const Color(0x14D97757), // 8% coral
            peakTiltY: 0.09,                     // ~5° Y rotation mid-flight
            peakCornerRadius: 36,                // stays rounded mid-flight
            // Press feedback:
            pressedScale: 0.98,
            pressedOverlayColor: Colors.black12,
            onTap: () { /* haptics, analytics */ },
            closedBuilder: (context) => SizedBox(
              width: 160, height: 80,
              child: const Center(child: Text('Open')),
            ),
            openBuilder: (context, _) => const DetailScreen(),
          ),
        ),
      ),
    );
  }
}
```

## 🧩 API surface

| Widget              | What it does                                                                                                                                | When to reach for it                                                                                |
| ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| **`MorphTile`**     | A pressable tile that morphs into a destination route. Wraps `OpenContainer` with idiomatic press feedback (subtle scale + tinted overlay). | 95% of callers — start here.                                                                        |
| **`MorphRecede`**   | Wraps a scaffold body so it scales down (and optionally translates) as a morph route opens, synced to `OpenContainer.activeProgress`.       | The "host UI is stepping back" feel.                                                                |
| **`OpenContainer`** | The morph route itself.                                                                                                                     | When you need finer control than `MorphTile` gives — programmatic open, custom press feedback, etc. |
| **`MorphPage`**    | A `Page` that opens its screen as a morph out of the `MorphSource` with the same `tag`. | Page-based routing: `Navigator.pages`, go_router.                                                   |
| **`MorphSource`**  | Marks the widget a `MorphPage` grows out of. Paints only its child at rest and opens nothing itself.                                         | Pair with `MorphPage`; the child's own tap handler navigates.                                       |

Full dartdoc lives next to each class in `lib/src/`.

### 🧭 With go_router

Wrap the widget the screen grows out of in a `MorphSource`, and build the route with a `MorphPage` that has the same `tag`:

```dart
MorphSource(
  tag: 'search',
  child: IconButton(onPressed: () => context.push('/search'), icon: const Icon(Icons.search)),
)

GoRoute(
  path: '/search',
  pageBuilder: (context, state) => MorphPage<void>(
    key: state.pageKey,
    tag: 'search',
    child: const SearchScreen(),
  ),
)
```

If no `MorphSource` with that tag is on screen, the page opens with the platform's normal transition. `MorphPage` takes the same `open*`, duration, scrim, blur and tilt knobs as `OpenContainer`, plus `curve`, `peakCornerRadius` and `swipeBack`. Its fades and colour follow the card's size, so opening, closing and dragging look the same at the same size; it has no `transitionType` or `middleColor`. `MorphSource.closedColor` defaults to the page's `openColor` (an opaque card), and `closedShape` defaults to a pill that squares off steadily as the card grows.

### 👆 Closing with a gesture

Every morph route can be closed with a gesture: an edge swipe on iOS and macOS, predictive back on Android. Set `swipeBack` on `MorphTile`, `OpenContainer` or `MorphPage` to choose what it does:

| Value | iOS and macOS | Android |
|---|---|---|
| `MorphSwipeBack.morph` (default) | the card shrinks towards its tile under the finger | the back gesture previews the closing morph |
| `MorphSwipeBack.slide` | the page slides away like the native back swipe, with the screen below moving in behind it | same as `morph` |
| `MorphSwipeBack.none` | no swipe | back closes without a preview |

A close button or a pop from code always plays the closing morph. The gesture is off under `PopScope(canPop: false)`. Use `none` when a screen has its own horizontal gesture at the edge. On Android, predictive back needs `android:enableOnBackInvokedCallback="true"` in the manifest when the app targets below API 36.

### 🎛 Tunable knobs you'll actually reach for

On `MorphTile` / `OpenContainer`:

- `transitionDuration` / `reverseTransitionDuration` — open vs close timing. Defaults are `300ms` / same. We recommend `460ms` open, `340ms` close (Emil Kowalski's "exits should be snappier than entrances").
- `openBlurSigma` — Gaussian blur on the underlying screen at full open. `0` = off. `8–12` reads as "out of focus" without becoming frosted glass.
- `scrimColor` — color washed over the underlying screen. Default transparent. Low-alpha brand accent (e.g. `0x14D97757`) gives a warm signal without being a tint.
- `peakTiltY` / `peakTiltX` — radians of rotation at the morph's midpoint (0 at both endpoints, peak at 0.5, follows `sin(π·t)`). `0.05–0.10 rad` ≈ 3°–6°. More than that flips.
- `tiltPerspective` — `1 / focal-length` for the 3D matrix. `0.0015` ≈ 660-unit focal length.
- `curve` / `reverseCurve` — shape of the morph. Default `Curves.fastOutSlowIn`; the close uses it flipped.
- `peakCornerRadius` — keeps the card's corners at least this round in the middle of the morph. Default `0`. `30–40` looks close to an iOS app opening.
- `transitionType` — `fade` (default) or `fadeThrough`. `fadeThrough` cross-fades through `middleColor` (default: `openColor`).

On `MorphRecede`:

- `scaleFloor` — scale at full open (default `0.94`). `1.0` disables.
- `curve` — applied to the raw progress before scaling. Default `Curves.ease` (gentle, symmetric on close). Aggressive ease-out feels "snappy" on close.
- `peakCornerRadius` — rounds the screen's corners as it steps back. Default `0`.
- `progress` — drive the recede from something else. By default it follows the morphs opened above it.

## ♿ Accessibility

`morph_route` respects Reduce Motion (iOS: `AccessibilityFeatures.reduceMotion`, from Settings → Accessibility → Motion; Android "Remove animations": `MediaQuery.disableAnimations`). When it is on, `OpenContainer` / `MorphTile` swap the morph for a cross-fade, and 3D tilt, `MorphRecede` scale and the `MorphTile` press scale are disabled. The scrim, blur and press tint are kept. The setting is read when a route is pushed or popped.

`MorphTile` is exposed to screen readers (VoiceOver / TalkBack) as a button, and can be focused and opened with Enter or Space. An opened morph is announced as a new screen.

## ⚠️ Caveats

- **`BackdropFilter` is real GPU work.** The package skips the `BackdropFilter` layer entirely when `blurSigma <= 0.01`, but at non-zero values it samples and blurs the underlying tree every frame of the morph. Budget accordingly on low-end devices.
- **Tilt and hit-testing.** A tilted card has a tilted hit region. Input is only ignored while the route is closing or being swiped, so during the opening a tap near the edge of a strongly tilted card can miss.
- **Ink widgets and `package:flutter/material.dart`.** The closed content is copied into the route under a transparent `material_ui` `Material`. An app still on `package:flutter/material.dart` has a different `Material` class, so an `InkWell` or `ListTile` inside a `MorphSource` or `closedBuilder` needs its own `Material` inside the tile.

## Attribution

`OpenContainer` is vendored from [`package:animations`](https://github.com/flutter/packages/tree/main/packages/animations) (BSD-3, Flutter Authors), with several modifications documented in the file header. We retain the original copyright and add ours, both under BSD-3.

## License

BSD-3-Clause. See [LICENSE](LICENSE).
