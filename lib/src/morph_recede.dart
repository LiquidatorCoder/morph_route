// Part of the morph animation system.
//
// `MorphRecede` is the scaffold-level helper — wrap your top-level body with
// it to get the iOS "underlying screen recedes" feel: the content scales down
// as a [MorphTile] / [OpenContainer] route opens, and back up as it closes.
//
// Synced to the morph routes by default; pass a custom [Listenable<double>] to
// drive it off any other source.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'morph_progress.dart';
import 'morph_recede_marker.dart';
import 'open_container.dart';
import 'reduce_motion.dart';

/// Scales [child] down (and optionally translates) as a morph route opens,
/// driven by a [Listenable<double>] (defaults to [OpenContainer.activeProgress]).
///
/// Wrap your top-level scaffold body in this:
///
/// ```dart
/// Scaffold(
///   body: MorphRecede(
///     child: BottomBar(...),
///   ),
/// )
/// ```
///
/// At rest (progress = 0): identity transform.
/// At full open (progress = 1): `child` is scaled to [scaleFloor] from
/// [alignment], optionally translated by [translateOffset].
///
/// When Reduce Motion is on (iOS: `AccessibilityFeatures.reduceMotion`; Android
/// "Remove animations": `MediaQuery.disableAnimations`), no scale or
/// translation is applied: the child stays at identity at every progress.
///
/// By default it follows the morph routes opened above it, on a navigator that
/// contains this widget or is contained by it (not one in another tab). Routes
/// already live when it is built (the one it sits in, or one under its page)
/// are ignored.
/// While no morph route is live it follows [OpenContainer.activeProgress].
class MorphRecede extends StatefulWidget {
  /// Creates a widget that recedes [child] as a morph route opens.
  const MorphRecede({
    super.key,
    required this.child,
    this.scaleFloor = 0.94,
    this.curve = Curves.ease,
    this.alignment = Alignment.center,
    this.translateOffset = Offset.zero,
    this.progress,
    this.peakCornerRadius = 0.0,
  });

  /// The content that recedes.
  final Widget child;

  /// Scale at peak progress. 1.0 disables the scale (identity). 0.94 reads
  /// as "one card back"; 0.90 starts to feel like a stack-of-cards modal.
  final double scaleFloor;

  /// Curve applied to the raw [progress] value before scaling/translating.
  /// `Curves.ease` is symmetric on both directions and feels gentle on close.
  /// Aggressive ease-out (`easeOutCubic`) front-loads the change and makes
  /// the close snap back in the last 25% — usually undesirable.
  final Curve curve;

  /// Pivot for the scale transform. `Alignment.center` matches iOS's app-open
  /// feel; `Alignment.topCenter` would feel like a sheet sliding down.
  final Alignment alignment;

  /// Translation applied at peak progress (lerped from `Offset.zero`).
  /// Defaults to no translation — scale alone is usually enough.
  final Offset translateOffset;

  /// Progress source (0–1). Null follows the morph routes, as described above.
  /// Pass a custom [Listenable] to drive the recede off something else (e.g. a
  /// drawer's animation).
  final ValueListenable<double>? progress;

  /// Corner radius of [child] at peak progress, rounding as it recedes. At
  /// rest nothing is clipped. Default 0.
  final double peakCornerRadius;

  @override
  State<MorphRecede> createState() => _MorphRecedeState();
}

class _MorphRecedeState extends State<MorphRecede> {
  // Whether to follow each live route, decided once per route.
  final Map<Route<Object?>, bool> _follows = <Route<Object?>, bool>{};
  late final Listenable _morphs = Listenable.merge(<Listenable>[morphProgress, OpenContainer.activeProgress]);

  @override
  void initState() {
    super.initState();
    for (final Route<Object?> route in morphProgress.live) {
      _follows[route] = false;
    }
  }

  double get _raw {
    final ValueListenable<double>? progress = widget.progress;
    if (progress != null) return progress.value;
    _follows.removeWhere((Route<Object?> route, _) => !morphProgress.contains(route));
    if (morphProgress.isEmpty) return OpenContainer.activeProgress.value;
    return morphProgress.maxWhere((Route<Object?> route) => _follows[route] ??= _isRelated(route));
  }

  // Whether the route's navigator and this widget are on one branch of the
  // tree: not so for a morph in another tab's navigator.
  bool _isRelated(Route<Object?> route) {
    final BuildContext? navigator = route.navigator?.context;
    return navigator != null && (_isBelow(context, navigator) || _isBelow(navigator, context));
  }

  static bool _isBelow(BuildContext child, BuildContext ancestor) {
    var found = false;
    child.visitAncestorElements((Element element) {
      found = identical(element, ancestor);
      return !found;
    });
    return found;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.progress ?? _morphs,
      builder: (context, child) {
        // Read per tick: the iOS flag is not a MediaQuery field, so it never triggers a rebuild.
        final reduceMotion = reduceMotionOf(context);
        final t = reduceMotion ? 0.0 : widget.curve.transform(_raw.clamp(0.0, 1.0));
        final scale = 1.0 - (1.0 - widget.scaleFloor) * t;
        final radius = widget.peakCornerRadius * t;
        // The clip stays in the tree so the child keeps its State.
        Widget result = Transform.scale(
          scale: scale,
          alignment: widget.alignment,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius > 0 ? radius : 0),
            clipBehavior: radius > 0 ? Clip.antiAlias : Clip.none,
            child: child,
          ),
        );
        if (widget.translateOffset != Offset.zero) {
          result = Transform.translate(offset: widget.translateOffset * t, child: result);
        }
        // The outer marker pairs with the inner one below so [OpenContainer]
        // can measure its tile without this widget's transforms.
        return MorphRecedeMarker(isInner: false, child: result);
      },
      // Built once: the transformed body re-composites instead of repainting
      // each frame.
      child: MorphRecedeMarker(isInner: true, child: RepaintBoundary(child: widget.child)),
    );
  }
}
