// Part of the morph animation system.
//
// `MorphTile` is the high-level convenience widget — it wraps [OpenContainer]
// with the press-state feedback (scale + optional tinted overlay) that 95% of
// callers want, so you don't have to wire `tappable: false` plumbing yourself.
//
// Use [OpenContainer] directly when you need finer control (e.g. opening
// programmatically via a controller, or skipping press feedback).

import 'package:flutter/widgets.dart';

import 'open_container.dart';
import 'reduce_motion.dart';

/// A pressable tile that morphs into a destination route via [OpenContainer].
///
/// Combines the [OpenContainer] morph with idiomatic press feedback (subtle
/// scale + optional color overlay), driven by an internal [GestureDetector].
/// On tap, the tile expands into a full-screen route built by [openBuilder].
///
/// All [OpenContainer] visual parameters are exposed as pass-throughs.
///
/// When Reduce Motion is on (iOS: `AccessibilityFeatures.reduceMotion`; Android
/// "Remove animations": `MediaQuery.disableAnimations`), the press scale
/// is disabled (the tint overlay stays) and [OpenContainer]'s cross-fade
/// replaces the morph.
///
/// The tile can be focused and activated from a keyboard (Enter or Space). With
/// keyboard focus or a mouse over it, [pressedOverlayColor] shows at half
/// strength.
///
/// ### Example
///
/// ```dart
/// MorphTile(
///   transitionDuration: const Duration(milliseconds: 460),
///   reverseTransitionDuration: const Duration(milliseconds: 340),
///   closedColor: Colors.white,
///   openColor: Colors.white,
///   closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
///   closedShadows: const [BoxShadow(blurRadius: 4, color: Colors.black12)],
///   openBlurSigma: 12,
///   peakTiltY: 0.08,
///   pressedOverlayColor: Colors.black12,
///   onTap: HapticFeedback.lightImpact,
///   closedBuilder: (context) => SizedBox(
///     height: 76,
///     child: Center(child: Text('Open')),
///   ),
///   openBuilder: (context, _) => const DetailScreen(),
/// )
/// ```
@optionalTypeArgs
class MorphTile<T extends Object?> extends StatefulWidget {
  /// Creates a tile that opens [openBuilder] when tapped.
  const MorphTile({
    super.key,
    required this.closedBuilder,
    required this.openBuilder,
    // OpenContainer pass-through — see [OpenContainer] for docs.
    this.closedColor = const Color(0xFFFFFFFF),
    this.openColor = const Color(0xFFFFFFFF),
    this.middleColor,
    this.closedShape = const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4.0))),
    this.openShape = const RoundedRectangleBorder(),
    this.closedShadows,
    this.openShadows,
    this.scrimColor = const Color(0x00000000),
    this.closedBlurSigma = 0.0,
    this.openBlurSigma = 0.0,
    this.peakTiltY = 0.0,
    this.peakTiltX = 0.0,
    this.tiltPerspective = 0.0015,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.reverseTransitionDuration,
    this.transitionType = ContainerTransitionType.fade,
    this.useRootNavigator = true,
    this.routeSettings,
    this.onClosed,
    this.clipBehavior = Clip.antiAlias,
    // Press-feedback options.
    this.pressedScale = 0.98,
    this.pressedOverlayColor,
    this.pressedAnimDuration = const Duration(milliseconds: 120),
    this.onTap,
    this.curve = Curves.fastOutSlowIn,
    this.reverseCurve,
    this.peakCornerRadius = 0.0,
    this.swipeBack = MorphSwipeBack.morph,
  });

  /// Builds the closed-state content. Sizing is the consumer's responsibility
  /// (typically a `SizedBox(height: ...)` wrapping the content).
  final WidgetBuilder closedBuilder;

  /// Builds the open-state route content. The provided `action` callback can
  /// be invoked to close the route programmatically.
  final OpenContainerBuilder<T> openBuilder;

  // --- OpenContainer pass-through ---

  /// See [OpenContainer.closedColor].
  final Color closedColor;

  /// See [OpenContainer.openColor].
  final Color openColor;

  /// See [OpenContainer.middleColor].
  final Color? middleColor;

  /// See [OpenContainer.closedShape].
  final ShapeBorder closedShape;

  /// See [OpenContainer.openShape].
  final ShapeBorder openShape;

  /// See [OpenContainer.closedShadows].
  final List<BoxShadow>? closedShadows;

  /// See [OpenContainer.openShadows].
  final List<BoxShadow>? openShadows;

  /// See [OpenContainer.scrimColor].
  final Color scrimColor;

  /// See [OpenContainer.closedBlurSigma].
  final double closedBlurSigma;

  /// See [OpenContainer.openBlurSigma].
  final double openBlurSigma;

  /// See [OpenContainer.peakTiltY].
  final double peakTiltY;

  /// See [OpenContainer.peakTiltX].
  final double peakTiltX;

  /// See [OpenContainer.tiltPerspective].
  final double tiltPerspective;

  /// See [OpenContainer.transitionDuration].
  final Duration transitionDuration;

  /// See [OpenContainer.reverseTransitionDuration].
  final Duration? reverseTransitionDuration;

  /// See [OpenContainer.transitionType].
  final ContainerTransitionType transitionType;

  /// See [OpenContainer.useRootNavigator]. Defaults to true here.
  final bool useRootNavigator;

  /// See [OpenContainer.routeSettings].
  final RouteSettings? routeSettings;

  /// See [OpenContainer.onClosed].
  final ClosedCallback<T?>? onClosed;

  /// See [OpenContainer.clipBehavior].
  final Clip clipBehavior;

  /// See [OpenContainer.curve].
  final Curve curve;

  /// See [OpenContainer.reverseCurve].
  final Curve? reverseCurve;

  /// See [OpenContainer.peakCornerRadius].
  final double peakCornerRadius;

  /// See [OpenContainer.swipeBack].
  final MorphSwipeBack swipeBack;

  // --- Press feedback ---

  /// Scale applied to the closed content while pressed. 1.0 disables the
  /// scale animation. Default 0.98 — the smallest scale that reads as
  /// "pressed" without being distracting.
  final double pressedScale;

  /// Tint painted while pressed, between [closedColor] and the content, and at
  /// half strength under keyboard focus or a mouse. `null` disables it. Useful
  /// for a "pressed tint" — e.g. a light gray over a white surface. Animates
  /// between transparent and this color.
  final Color? pressedOverlayColor;

  /// Duration for both scale and overlay animations on press. 100–160ms is
  /// the responsive range for button feedback.
  final Duration pressedAnimDuration;

  /// Fired the instant the user taps and the morph begins to open. Use for
  /// haptics, analytics, or any side effect that should happen alongside the
  /// route push (not after).
  final VoidCallback? onTap;

  @override
  State<MorphTile<T>> createState() => _MorphTileState<T>();
}

class _MorphTileState<T extends Object?> extends State<MorphTile<T>> {
  final GlobalKey<OpenContainerState<T>> _containerKey = GlobalKey<OpenContainerState<T>>();
  bool _down = false;
  bool _focused = false;
  bool _hovered = false;

  void _open(VoidCallback openContainer) {
    // The container ignores the call, so there is nothing to announce.
    if (_containerKey.currentState?.isOpen ?? false) return;
    widget.onTap?.call();
    openContainer();
  }

  Color _overlayColor(Color pressed) {
    if (_down) return pressed;
    // Fade by alpha only: lerping to transparent black would pass through grey.
    return pressed.withValues(alpha: _focused || _hovered ? pressed.a / 2 : 0);
  }

  @override
  Widget build(BuildContext context) {
    Widget tile = OpenContainer<T>(
      key: _containerKey,
      tappable: false, // we handle tap to drive press state
      curve: widget.curve,
      reverseCurve: widget.reverseCurve,
      peakCornerRadius: widget.peakCornerRadius,
      swipeBack: widget.swipeBack,
      closedColor: widget.closedColor,
      openColor: widget.openColor,
      middleColor: widget.middleColor,
      closedShape: widget.closedShape,
      openShape: widget.openShape,
      closedShadows: widget.closedShadows,
      openShadows: widget.openShadows,
      scrimColor: widget.scrimColor,
      closedBlurSigma: widget.closedBlurSigma,
      openBlurSigma: widget.openBlurSigma,
      peakTiltY: widget.peakTiltY,
      peakTiltX: widget.peakTiltX,
      tiltPerspective: widget.tiltPerspective,
      transitionDuration: widget.transitionDuration,
      reverseTransitionDuration: widget.reverseTransitionDuration,
      transitionType: widget.transitionType,
      useRootNavigator: widget.useRootNavigator,
      routeSettings: widget.routeSettings,
      onClosed: widget.onClosed,
      clipBehavior: widget.clipBehavior,
      closedBuilder: (context, openContainer) {
        Widget closed = widget.closedBuilder(context);

        // Optional tint overlay on press. Sits on top of [closedColor] so the
        // resting state stays whatever the consumer specified.
        if (widget.pressedOverlayColor != null) {
          closed = AnimatedContainer(
            duration: widget.pressedAnimDuration,
            curve: Curves.easeOutCubic,
            color: _overlayColor(widget.pressedOverlayColor!),
            child: closed,
          );
        }

        return Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapCancel: () => setState(() => _down = false),
            onTapUp: (_) => setState(() => _down = false),
            onTap: () => _open(openContainer),
            child: closed,
          ),
        );
      },
      openBuilder: widget.openBuilder,
    );

    // Outside the container, so the closed copy in the route is not a second
    // focus target and focus stays here while the route is open.
    tile = FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      onShowHoverHighlight: (value) => setState(() => _hovered = value),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _open(() => _containerKey.currentState?.openContainer());
            return null;
          },
        ),
      },
      child: tile,
    );

    // Scale-on-press wraps the whole container (background, shape, shadow, content) so the card scales as one, and
    // stays out of the closed copy rendered inside the route. Skipped when scale == 1.0 to avoid an extra Transform.
    // Under Reduce Motion the target stays 1.0 (the wrapper remains so the tree shape, and State, survive a toggle).
    final bool reduceMotion = reduceMotionOf(context);
    if (widget.pressedScale != 1.0) {
      tile = AnimatedScale(
        scale: _down && !reduceMotion ? widget.pressedScale : 1.0,
        duration: widget.pressedAnimDuration,
        curve: Curves.easeOutCubic,
        child: tile,
      );
    }
    return tile;
  }
}
