// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
//
// ----------------------------------------------------------------------------
// Vendored from `package:animations/src/open_container.dart`
// (https://github.com/flutter/packages/blob/main/packages/animations/lib/src/open_container.dart)
// with the following modifications:
//
//   1. Removed `Material` widgets — replaced with `Container` + `ShapeDecoration`
//      so we don't inherit Material's ink splash, default elevation paint, or
//      `animationDuration` for color changes. The brand has its own shadow
//      tokens; Material elevation was always a fight.
//   2. Dropped `closedElevation` / `openElevation` and the elevation tween.
//      Use `closedShadows` / `openShadows` exclusively.
//   3. Made the scrim color tunable via `scrimColor` (was hard-coded to
//      `Colors.black54`). Default is transparent — depth comes from the home
//      shell receding via Transform.scale, not a heavy black wash. Also
//      added `closedBlurSigma` / `openBlurSigma` — a `BackdropFilter` with a
//      Gaussian blur that lerps with the morph curve, so the underlying
//      screen progressively goes out of focus during the transition.
//   4. Added `activeProgress` — a static `ValueNotifier<double>` published
//      every animation tick so widgets outside the route (e.g. the home shell)
//      can react in lock-step (used to drive the scale-down recede). With
//      several morph routes open it is the max over them (`morph_progress.dart`).
//   5. Added `reverseTransitionDuration` — defaults to `transitionDuration`
//      to match upstream behavior, but can be overridden so the close runs
//      faster than the open ("exits should be snappier than entrances").
//   6. Added `peakTiltY` / `peakTiltX` / `tiltPerspective` — iOS 26-style
//      3D tilt on the morphing card via `Matrix4.setEntry(3, 2, ...)` +
//      rotateY/rotateX, driven by `sin(π·t)` so the tilt peaks at midpoint
//      and is 0 at both endpoints (closed tile and full-screen).
//   7. The source rect is re-measured on pop (so a rotation, keyboard or list
//      scroll while open still lands the close on the real tile), but through
//      `morphTransformTo` instead of `getTransformTo(navigator)`. It skips
//      the transforms of any `MorphRecede` between the tile and the navigator
//      (marked by an internal render-object pair) — the recede scale would
//      otherwise land the close at a transformed (wrong) rect — and still
//      honours every other ancestor transform, like upstream. The placeholder
//      is re-established at the tile's untransformed layout size so
//      `_HideableState.isInTree` flips back to false and `buildPage` renders
//      the closed copy during the close morph.
//   8. Per-route caching: the `CurvedAnimation` (recreated only when the
//      interrupted flag flips, disposed with the route), the fade
//      `Animation`s and the open/closed `Builder` widgets are built once, so
//      the morph no longer allocates listeners or rebuilds both screens every
//      frame. The closed copy fading out inside the route ignores pointers.
//   9. Honours Reduce Motion (iOS: `AccessibilityFeatures.reduceMotion`; Android
//      "Remove animations": `MediaQuery.disableAnimations`), read when the
//      route is pushed and popped: the rect morph and the 3D tilt are replaced
//      by a full-screen cross-fade of the open content over the (static)
//      closed copy. Scrim, blur, durations and `activeProgress` are unchanged.
//  10. A finger-driven slide (`MorphSwipeBack.slide`, see `morph_page.dart`)
//      shows the final open layout while it is translated, keeps the source
//      widget visible and publishes an `activeProgress` of 0.
//  11. Every morph route closes interactively (`morph_back.dart`): the iOS and
//      macOS edge swipe and Android predictive back, released with a spring.
//  12. Added `curve`, `reverseCurve` and `peakCornerRadius`.
//  13. The closed copy in flight keeps the source's inherited themes,
//      `MediaQuery` and `Directionality`; the page takes its text and icon
//      defaults from the source.
//  14. The fades are explicit sequences per direction instead of flipped
//      weights (`_Fades`), and an outline on one end only fades in its own colour.
//  15. `closeContainer` only ever closes its own route, a second `openContainer`
//      is ignored while the first route is alive, and a route removed without
//      a pop animation gives the source back.
// ----------------------------------------------------------------------------

import 'dart:math' as math;
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransition;
import 'package:flutter/foundation.dart' show ValueListenable, clampDouble, defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Material, MaterialRouteTransitionMixin, MaterialType;

import 'morph_progress.dart';
import 'morph_recede_marker.dart';
import 'reduce_motion.dart';

part 'morph_back.dart';
part 'morph_page.dart';

/// Signature for `action` callback function provided to [OpenContainer.openBuilder].
typedef CloseContainerActionCallback<S> = void Function({S? returnValue});

/// Signature for a function that creates a [Widget] in open state within an
/// [OpenContainer].
typedef OpenContainerBuilder<S> = Widget Function(BuildContext context, CloseContainerActionCallback<S> action);

/// Signature for a function that creates a [Widget] in closed state within an
/// [OpenContainer].
typedef CloseContainerBuilder = Widget Function(BuildContext context, VoidCallback action);

/// The [OpenContainer] widget's fade transition type.
///
/// Opening and closing have their own timings. A transition reversed mid-flight
/// retraces its way, and while a gesture owns it (and always for [MorphPage])
/// the fades follow the card's size instead.
enum ContainerTransitionType {
  /// Cross-fades the two elements over a short overlap, the outgoing one
  /// leaving first.
  fade,

  /// Fades the outgoing element out, then fades the incoming element in once
  /// the outgoing element has completely faded out.
  fadeThrough,
}

/// Callback function which is called when the [OpenContainer] is closed.
typedef ClosedCallback<S> = void Function(S data);

/// A container that grows to fill the screen to reveal new content when tapped.
///
/// When Reduce Motion is on (iOS: `AccessibilityFeatures.reduceMotion`; Android
/// "Remove animations": `MediaQuery.disableAnimations`), the morph and the
/// 3D tilt are replaced by a full-screen cross-fade of the open content over
/// the closed tile; scrim, blur, durations and [activeProgress] are unchanged.
/// The setting is read when the route is pushed and popped.
///
/// The open container closes interactively: with an edge swipe on iOS and
/// macOS, and with predictive back on Android (see [swipeBack]).
@optionalTypeArgs
class OpenContainer<T extends Object?> extends StatefulWidget {
  /// Creates a container that opens [openBuilder] out of [closedBuilder].
  const OpenContainer({
    super.key,
    this.closedColor = const Color(0xFFFFFFFF),
    this.openColor = const Color(0xFFFFFFFF),
    this.middleColor,
    this.closedShape = const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(4.0))),
    this.openShape = const RoundedRectangleBorder(),
    this.onClosed,
    required this.closedBuilder,
    required this.openBuilder,
    this.tappable = true,
    this.transitionDuration = const Duration(milliseconds: 300),
    this.reverseTransitionDuration,
    this.transitionType = ContainerTransitionType.fade,
    this.useRootNavigator = false,
    this.routeSettings,
    this.clipBehavior = Clip.antiAlias,
    this.closedShadows,
    this.openShadows,
    this.scrimColor = const Color(0x00000000),
    this.closedBlurSigma = 0.0,
    this.openBlurSigma = 0.0,
    this.peakTiltY = 0.0,
    this.peakTiltX = 0.0,
    this.tiltPerspective = 0.0015,
    this.curve = Curves.fastOutSlowIn,
    this.reverseCurve,
    this.peakCornerRadius = 0.0,
    this.swipeBack = MorphSwipeBack.morph,
  });

  /// Live progress (0–1) of the morph routes, published every animation tick:
  /// the max over all of them when several are open, 0 when none is.
  static final ValueNotifier<double> activeProgress = morphProgress.active;

  /// Color of the card when closed.
  final Color closedColor;

  /// Color of the card when open.
  final Color openColor;

  /// Background color during the transition when [transitionType] is
  /// [ContainerTransitionType.fadeThrough]. Defaults to [openColor].
  final Color? middleColor;

  /// Shape of the card when closed.
  final ShapeBorder closedShape;

  /// Shape of the card when open.
  final ShapeBorder openShape;

  /// Called with the route's result when the container starts to close.
  final ClosedCallback<T?>? onClosed;

  /// Builds the closed content. Call its `action` to open the container.
  final CloseContainerBuilder closedBuilder;

  /// Builds the open content. Call its `action` to close the container.
  final OpenContainerBuilder<T> openBuilder;

  /// Whether a tap anywhere on the closed content opens the container.
  final bool tappable;

  /// Duration of the opening morph.
  final Duration transitionDuration;

  /// Duration for the closing morph. Defaults to [transitionDuration] when
  /// null. Per Emil's principle "exits should be snappier than entrances",
  /// callers typically pass ~70-80% of [transitionDuration].
  final Duration? reverseTransitionDuration;

  /// Type of fade transition between closed and open content.
  final ContainerTransitionType transitionType;

  /// Whether the route is pushed on the root navigator instead of the nearest.
  final bool useRootNavigator;

  /// Settings of the pushed route.
  final RouteSettings? routeSettings;

  /// How the closed card clips its content.
  final Clip clipBehavior;

  /// Shadows of the card when closed.
  final List<BoxShadow>? closedShadows;

  /// Shadows of the card when open.
  final List<BoxShadow>? openShadows;

  /// Color washed over the screen during the transition. Defaults to
  /// transparent — the brand uses scale-down recede on the underlying screen
  /// to provide depth, not a black scrim.
  final Color scrimColor;

  /// Gaussian blur sigma applied to the underlying screen at the start of the
  /// transition. Default 0 (no blur).
  final double closedBlurSigma;

  /// Gaussian blur sigma applied to the underlying screen when the container
  /// is fully open. Lerped from [closedBlurSigma] using the morph curve.
  /// Default 0 (no blur). Values around 8–12 read as "the background is now
  /// out of focus" without becoming a frosted-glass effect.
  final double openBlurSigma;

  /// Peak Y-axis rotation (radians) applied to the morphing card mid-flight,
  /// for an iOS 26-style 3D tilt. Tilt follows a `sin(π·t)` curve — 0 at both
  /// endpoints, peak at the midpoint. Default 0 (flat morph).
  ///
  /// Values that read as "lifting": 0.05–0.10 rad (≈3°–6°). More than that
  /// crosses into "flipping."
  final double peakTiltY;

  /// Peak X-axis rotation (radians). Same `sin(π·t)` curve as [peakTiltY].
  /// Subtle values (0.01–0.03 rad / ≈1°–2°) add a touch of "leaning back"
  /// without becoming a card-flip. Default 0.
  final double peakTiltX;

  /// Perspective applied via `Matrix4.setEntry(3, 2, value)` when either tilt
  /// is non-zero. ≈ `1 / focal-length`. 0.0015 ≈ a 660-unit focal length —
  /// pronounced enough to feel 3D, subtle enough to avoid distortion.
  final double tiltPerspective;

  /// Curve of the opening morph.
  final Curve curve;

  /// Curve of the closing morph. Null (the default) uses [curve] flipped. A
  /// close that interrupts the opening retraces [curve].
  final Curve? reverseCurve;

  /// Smallest corner radius of the card mid-flight, following `sin(π·t)` like
  /// the tilt, so both endpoints keep their own shape. Applies to
  /// [RoundedRectangleBorder] shapes only. Default 0.
  final double peakCornerRadius;

  /// What the back gesture does: the iOS and macOS edge swipe, or Android
  /// predictive back. [MorphSwipeBack.none] turns it off.
  final MorphSwipeBack swipeBack;

  @override
  State<OpenContainer<T?>> createState() => OpenContainerState<T>();
}

/// State of an [OpenContainer], reachable through a [GlobalKey] to open it
/// from code.
@optionalTypeArgs
class OpenContainerState<T> extends State<OpenContainer<T?>> {
  // Hides the closed widget in the source route while the container is open
  // (a copy of it is included inside [_OpenContainerRoute] where it fades out).
  // Hiding here avoids double-shadows / double-paint.
  final GlobalKey<_HideableState> _hideableKey = GlobalKey<_HideableState>();

  // Lets us hand the closed builder's State across from the source route
  // into the route's own copy.
  final GlobalKey _closedBuilderKey = GlobalKey();

  // The last route pushed; it owns the GlobalKeys until it is disposed.
  _OpenContainerRoute<T>? _route;

  /// Whether the container's route is alive, which includes its closing
  /// animation.
  bool get isOpen => _route != null && !_route!._isDisposed;

  /// Opens the container. Does nothing while [isOpen].
  Future<void> openContainer() async {
    if (isOpen) return;
    // Before `_route` is set: a throw here must not leave the container stuck.
    final NavigatorState navigator = Navigator.of(context, rootNavigator: widget.useRootNavigator);
    final Color middleColor = widget.middleColor ?? widget.openColor;
    final _OpenContainerRoute<T> route = _route = _OpenContainerRoute<T>(
      closedColor: widget.closedColor,
      openColor: widget.openColor,
      middleColor: middleColor,
      closedShape: widget.closedShape,
      openShape: widget.openShape,
      closedBuilder: widget.closedBuilder,
      openBuilder: widget.openBuilder,
      hideableKey: _hideableKey,
      closedBuilderKey: _closedBuilderKey,
      transitionDuration: widget.transitionDuration,
      reverseTransitionDuration: widget.reverseTransitionDuration ?? widget.transitionDuration,
      transitionType: widget.transitionType,
      routeSettings: widget.routeSettings,
      closedShadows: widget.closedShadows,
      openShadows: widget.openShadows,
      scrimColor: widget.scrimColor,
      closedBlurSigma: widget.closedBlurSigma,
      openBlurSigma: widget.openBlurSigma,
      peakTiltY: widget.peakTiltY,
      peakTiltX: widget.peakTiltX,
      tiltPerspective: widget.tiltPerspective,
      curve: widget.curve,
      reverseCurve: widget.reverseCurve,
      peakCornerRadius: widget.peakCornerRadius,
      swipeBack: widget.swipeBack,
    );
    final T? data = await navigator.push(route);
    if (widget.onClosed != null) {
      widget.onClosed!(data);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget closed = Container(
      clipBehavior: widget.clipBehavior,
      decoration: ShapeDecoration(color: widget.closedColor, shape: widget.closedShape, shadows: widget.closedShadows),
      child: Builder(
        key: _closedBuilderKey,
        builder: (BuildContext context) {
          return widget.closedBuilder(context, openContainer);
        },
      ),
    );

    return _Hideable(
      key: _hideableKey,
      child: Semantics(
        button: widget.tappable ? true : null,
        child: GestureDetector(onTap: widget.tappable ? openContainer : null, child: closed),
      ),
    );
  }
}

class _Hideable extends StatefulWidget {
  const _Hideable({super.key, required this.child});

  final Widget child;

  @override
  State<_Hideable> createState() => _HideableState();
}

class _HideableState extends State<_Hideable> {
  Size? get placeholderSize => _placeholderSize;
  Size? _placeholderSize;
  set placeholderSize(Size? value) {
    if (_placeholderSize == value) return;
    setState(() => _placeholderSize = value);
  }

  bool get isVisible => _visible;
  bool _visible = true;
  set isVisible(bool value) {
    if (_visible == value) return;
    setState(() => _visible = value);
  }

  bool get isInTree => _placeholderSize == null;

  @override
  Widget build(BuildContext context) {
    if (_placeholderSize != null) {
      return SizedBox.fromSize(size: _placeholderSize);
    }
    return Visibility(
      visible: _visible,
      maintainSize: true,
      maintainState: true,
      maintainAnimation: true,
      child: widget.child,
    );
  }
}

class _OpenContainerRoute<T> extends ModalRoute<T> {
  _OpenContainerRoute({
    required this.closedColor,
    required this.openColor,
    required this.middleColor,
    required ShapeBorder closedShape,
    required this.openShape,
    required this.closedBuilder,
    required this.openBuilder,
    required this.hideableKey,
    required this.closedBuilderKey,
    required this.transitionDuration,
    required this._reverseTransitionDuration,
    required this.transitionType,
    required RouteSettings? routeSettings,
    required this.closedShadows,
    required this.openShadows,
    required this.scrimColor,
    required double closedBlurSigma,
    required double openBlurSigma,
    required this.peakTiltY,
    required this.peakTiltX,
    required this.tiltPerspective,
    required this.curve,
    required this.reverseCurve,
    required this.peakCornerRadius,
    required this._swipeBack,
    this.sizeDriven = false,
  }) : _shadowsTween = _getShadowsTween(closedShadows, openShadows),
       _shapeTween = _ShapeTween(begin: closedShape, end: openShape),
       _openFades = _Fades.opening(transitionType, closedColor, middleColor, openColor),
       _closeFades = _Fades.closing(transitionType, closedColor, middleColor, openColor),
       // From the scrim's own colour: transparent black would pass through grey.
       _scrimTween = ColorTween(begin: scrimColor.withValues(alpha: 0), end: scrimColor),
       _blurTween = Tween<double>(begin: closedBlurSigma, end: openBlurSigma),
       super(settings: routeSettings);

  final Color closedColor;
  final Color openColor;
  final Color middleColor;
  final ShapeBorder openShape;
  final CloseContainerBuilder closedBuilder;
  final OpenContainerBuilder<T> openBuilder;
  final List<BoxShadow>? closedShadows;
  final List<BoxShadow>? openShadows;
  final Color scrimColor;

  // See [OpenContainerState._hideableKey].
  final GlobalKey<_HideableState> hideableKey;

  // See [OpenContainerState._closedBuilderKey].
  final GlobalKey closedBuilderKey;

  @override
  final Duration transitionDuration;
  final Duration _reverseTransitionDuration;

  @override
  Duration get reverseTransitionDuration => _reverseTransitionDuration;

  final ContainerTransitionType transitionType;

  final Animatable<List<BoxShadow>?> _shadowsTween;
  final _ShapeTween _shapeTween;
  // Fades of an uncurved morph, by direction.
  final _Fades _openFades;
  final _Fades _closeFades;
  final Animatable<Color?> _scrimTween;
  final Animatable<double> _blurTween;
  final double peakTiltY;
  final double peakTiltX;
  final double tiltPerspective;

  // Key for the open-state widget — keeps its State across the layout reshape
  // at the end of the animation when we drop the scaffolding.
  final GlobalKey _openBuilderKey = GlobalKey();

  // Position and size of the closed container within the enclosing Navigator.
  final RectTween _rectTween = RectTween();

  // Layout size of the closed container, ignoring ancestor transforms.
  Size? _sourceSize;

  // Reduce Motion, captured at push and pop so a mid-session toggle applies to
  // the next transition rather than flipping layout mid-flight.
  bool _reduceMotion = false;

  // Built once per route so Flutter can skip rebuilding the screens each frame.
  late Widget _openChild = _createOpenChild();

  Widget _createOpenChild() => Builder(
    key: _openBuilderKey,
    builder: (BuildContext context) {
      return openBuilder(context, closeContainer);
    },
  );

  late final Widget _closedChild = Builder(
    key: closedBuilderKey,
    builder: (BuildContext context) {
      // Pass a no-op for the open callback while we're already in the process
      // of opening.
      return closedBuilder(context, () {});
    },
  );

  CurvedAnimation? _curvedAnimation;
  bool? _curvedForInterrupted;
  final Map<Animatable<double>, Animation<double>> _fadeAnimations =
      Map<Animatable<double>, Animation<double>>.identity();

  // True for a route whose fades and colour follow the card's size progress
  // instead of the raw animation (see [_MorphPageRoute]), as every route does
  // while a gesture owns it.
  final bool sizeDriven;
  late final _Fades _sizeFades = _Fades.bySize(closedColor, openColor);

  final Curve curve;
  final Curve? reverseCurve;
  final double peakCornerRadius;

  final MorphSwipeBack _swipeBack;
  MorphSwipeBack get swipeBack => _swipeBack;

  void _didMeasureSource(Size size) {}

  // The room the closed card's border takes from its content at rest.
  EdgeInsetsGeometry get _closedPadding => _shapeTween.begin!.dimensions;

  // True while a finger-driven swipe owns the transition: the frame follows the
  // raw animation value (no curve). Only the Reduce Motion path still reads the
  // closing fades; the size-driven fades replace them in the full morph.
  bool _followsGesture = false;

  bool _isDisposed = false;

  // Taken from the source each time it is measured, so the closed copy looks
  // like the source and the page gets the source's text and icon defaults.
  CapturedThemes? _themes;
  // The wrapped closed copy, built once per capture.
  Widget? _wrappedClosedChild;
  MediaQueryData? _sourceMedia;
  TextDirection? _sourceDirection;
  TextStyle? _sourceTextStyle;
  IconThemeData? _sourceIconTheme;

  // True while the page slides as a whole instead of morphing (see
  // [MorphSwipeBack.slide]).
  final ValueNotifier<bool> _sliding = ValueNotifier<bool>(false);

  // The route below may keep and rebuild our delegated transition after we are
  // disposed, and a disposed notifier takes no listeners.
  ValueListenable<bool> get _slidingListenable => _isDisposed ? const AlwaysStoppedAnimation<bool>(false) : _sliding;

  Animation<double> _curvedFor(Animation<double> parent) {
    if (_followsGesture) return parent;
    final bool interrupted = _transitionWasInterrupted;
    if (_curvedAnimation == null || _curvedForInterrupted != interrupted) {
      _curvedAnimation?.dispose();
      _curvedForInterrupted = interrupted;
      _curvedAnimation = CurvedAnimation(
        parent: parent,
        curve: curve,
        reverseCurve: interrupted ? null : (reverseCurve ?? curve.flipped),
      );
    }
    return _curvedAnimation!;
  }

  Animation<double>? _fadeParent;

  Animation<double> _fadeFor(Animatable<double> tween, Animation<double> parent) {
    if (!identical(_fadeParent, parent)) {
      _fadeAnimations.clear();
      _fadeParent = parent;
    }
    // A curve may overshoot; an Interval may not be read outside 0–1.
    return _fadeAnimations.putIfAbsent(tween, () => tween.chain(const _ClampUnit()).animate(parent));
  }

  static Animatable<List<BoxShadow>?> _getShadowsTween(List<BoxShadow>? begin, List<BoxShadow>? end) {
    if (begin == null && end == null) {
      return ConstantTween<List<BoxShadow>?>(null);
    }
    return _ShadowsTween(begin: begin, end: end);
  }

  AnimationStatus? _lastAnimationStatus;
  AnimationStatus? _currentAnimationStatus;

  void _publishProgress() {
    final a = animation;
    if (a != null && !_isDisposed) morphProgress.publish(this, _sliding.value ? 0.0 : a.value);
  }

  void _startSlide() {
    _sliding.value = true;
    _publishProgress();
    _toggleHideable(hide: false);
  }

  void _endSlide() {
    if (!_sliding.value) return;
    _sliding.value = false;
    _publishProgress();
    _toggleHideable(hide: true);
  }

  void _attachToSource() {
    _reduceMotion = reduceMotionOf(hideableKey.currentContext!);
    _takeMeasurements();

    _publishProgress();
    animation!.addListener(_publishProgress);
    animation!.addStatusListener((AnimationStatus status) {
      _lastAnimationStatus = _currentAnimationStatus;
      _currentAnimationStatus = status;
      switch (status) {
        case AnimationStatus.dismissed:
          _toggleHideable(hide: false);
        case AnimationStatus.completed:
          _endSlide();
          _toggleHideable(hide: true);
        case AnimationStatus.forward:
        case AnimationStatus.reverse:
          break;
      }
    });
  }

  @override
  TickerFuture didPush() {
    _attachToSource();
    return super.didPush();
  }

  @override
  bool didPop(T? result) {
    // A pop can come before the first build.
    _reduceMotion = reduceMotionOf(subtreeContext ?? navigator!.context);
    // Re-measure both the navigator and the source rect: either may have moved
    // while the route was open (rotation, keyboard, list scroll). The source
    // rect is read through `morphTransformTo`, so a `MorphRecede` scale on the
    // underlying screen does not skew the close target.
    // A pop that only removes a local history entry leaves the route open.
    if (!_sliding.value && !willHandlePopInternally) _takeMeasurements(delayForSourceRoute: true);
    return super.didPop(result);
  }

  @override
  void dispose() {
    _isDisposed = true;
    animation?.removeListener(_publishProgress);
    _curvedAnimation?.dispose();
    _curvedAnimation = null;
    morphProgress.remove(this);
    _sliding.dispose();
    final _HideableState? source = hideableKey.currentState;
    if (source != null && (!source.isVisible || !source.isInTree)) {
      // Route may be disposed without dismissing its animation if it's
      // removed by the navigator — restore the source widget's visibility.
      SchedulerBinding.instance
        ..addPostFrameCallback((Duration d) => _toggleHideable(hide: false))
        ..ensureVisualUpdate();
    }
    super.dispose();
  }

  void _toggleHideable({required bool hide}) {
    if (hideableKey.currentState != null) {
      hideableKey.currentState!
        ..placeholderSize = null
        ..isVisible = !hide;
    }
  }

  void _takeMeasurements({bool delayForSourceRoute = false}) {
    final navigator = this.navigator!.context.findRenderObject()! as RenderBox;
    final Size navSize = _getSize(navigator);
    _rectTween.end = Offset.zero & navSize;

    void takeMeasurementsInSourceRoute([Duration? _]) {
      if (_isDisposed || !navigator.attached || hideableKey.currentContext == null) return;
      final Rect rect = _getRect(hideableKey, navigator);
      _sourceSize = (hideableKey.currentContext!.findRenderObject()! as RenderBox).size;
      // An unpainted source (a kept-alive list item) has no usable rect: keep
      // the last good one.
      if (rect.isFinite && !rect.isEmpty) {
        _rectTween.begin = rect;
      } else {
        _rectTween.begin ??= Alignment.center.inscribe(_sourceSize!, _rectTween.end!);
      }
      _captureSource(hideableKey.currentContext!);
      _didMeasureSource(_sourceSize!);
      // Always re-establish the placeholder so the source widget is replaced
      // by a SizedBox while the route owns the visual. This is what makes
      // `_HideableState.isInTree` return false, which is the gate buildPage
      // uses to decide whether to render the closed copy inside the route.
      // (When the route is fully open, the status listener sets
      // `placeholderSize = null` so the underlying `Visibility` takes over;
      // re-setting it on pop re-arms the closed copy for the close morph.)
      if (_sourceSize != null) {
        hideableKey.currentState!.placeholderSize = _sourceSize;
      }
    }

    if (delayForSourceRoute) {
      SchedulerBinding.instance.addPostFrameCallback(takeMeasurementsInSourceRoute);
    } else {
      takeMeasurementsInSourceRoute();
    }
  }

  Size _getSize(RenderBox render) {
    assert(render.hasSize);
    return render.size;
  }

  Rect _getRect(GlobalKey key, RenderBox ancestor) {
    assert(key.currentContext != null);
    assert(ancestor.hasSize);
    final render = key.currentContext!.findRenderObject()! as RenderBox;
    assert(render.hasSize);
    return MatrixUtils.transformRect(morphTransformTo(render, ancestor), Offset.zero & render.size);
  }

  // Reads without depending: this runs outside the source's build.
  void _captureSource(BuildContext source) {
    _themes = InheritedTheme.capture(from: source, to: navigator!.context);
    _sourceMedia = source.getInheritedWidgetOfExactType<MediaQuery>()?.data;
    _sourceDirection = source.getInheritedWidgetOfExactType<Directionality>()?.textDirection;
    _sourceTextStyle = source.getInheritedWidgetOfExactType<DefaultTextStyle>()?.style;
    _sourceIconTheme = source.getInheritedWidgetOfExactType<IconTheme>()?.data;
    _wrappedClosedChild = null;
  }

  // The closed copy as the source would show it, out of the focus order.
  Widget get _closedCopy => _wrappedClosedChild ??= _inSourceContext(_closedChild);

  Widget _inSourceContext(Widget child) {
    // Ink needs a Material, which the route has none of. The source's own text
    // style wins.
    Widget result = Material(
      type: MaterialType.transparency,
      textStyle: _sourceTextStyle,
      child: _themes?.wrap(child) ?? child,
    );
    if (_sourceDirection != null) result = Directionality(textDirection: _sourceDirection!, child: result);
    if (_sourceMedia != null) result = MediaQuery(data: _sourceMedia!, child: result);
    return ExcludeFocus(child: result);
  }

  // [shape] with every corner at least `peakCornerRadius * sin(π·t)`.
  ShapeBorder _roundMidFlight(ShapeBorder shape, double t) {
    if (peakCornerRadius <= 0 || t <= 0 || t >= 1 || shape is! RoundedRectangleBorder) return shape;
    final double floor = peakCornerRadius * math.sin(t * math.pi);
    final BorderRadius radius = shape.borderRadius.resolve(_sourceDirection ?? TextDirection.ltr);
    Radius raised(Radius r) => Radius.elliptical(math.max(r.x, floor), math.max(r.y, floor));
    return RoundedRectangleBorder(
      side: shape.side,
      borderRadius: BorderRadius.only(
        topLeft: raised(radius.topLeft),
        topRight: raised(radius.topRight),
        bottomLeft: raised(radius.bottomLeft),
        bottomRight: raised(radius.bottomRight),
      ),
    );
  }

  bool get _transitionWasInterrupted {
    var wasInProgress = false;
    var isInProgress = false;

    switch (_currentAnimationStatus) {
      case AnimationStatus.completed:
      case AnimationStatus.dismissed:
        isInProgress = false;
      case AnimationStatus.forward:
      case AnimationStatus.reverse:
        isInProgress = true;
      case null:
        break;
    }
    switch (_lastAnimationStatus) {
      case AnimationStatus.completed:
      case AnimationStatus.dismissed:
        wasInProgress = false;
      case AnimationStatus.forward:
      case AnimationStatus.reverse:
        wasInProgress = true;
      case null:
        break;
    }
    return wasInProgress && isInProgress;
  }

  void closeContainer({T? returnValue}) {
    // False once popping, removed or disposed.
    if (!isActive) return;
    // Local history entries (a bottom sheet) would take the pop instead.
    while (isCurrent && willHandlePopInternally) {
      navigator!.pop();
    }
    if (!isActive) return;
    if (isCurrent) {
      navigator!.pop(returnValue);
    } else {
      navigator!.removeRoute(this, returnValue);
    }
  }

  bool get _slides => _hasBackEdge && swipeBack == MorphSwipeBack.slide;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => _slides ? _buildParallax : null;

  Widget _buildParallax(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) {
    return ValueListenableBuilder<bool>(
      valueListenable: _slidingListenable,
      child: child,
      builder: (BuildContext context, bool sliding, Widget? child) => CupertinoPageTransition(
        primaryRouteAnimation: kAlwaysCompleteAnimation,
        secondaryRouteAnimation: sliding ? secondaryAnimation : kAlwaysDismissedAnimation,
        linearTransition: true,
        child: child!,
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _MorphBackGestureDetector<T>(
      route: this,
      child: !_slides
          ? child
          : ValueListenableBuilder<bool>(
              valueListenable: _slidingListenable,
              child: child,
              builder: (BuildContext context, bool sliding, Widget? child) => CupertinoPageTransition(
                primaryRouteAnimation: sliding ? animation : kAlwaysCompleteAnimation,
                secondaryRouteAnimation: kAlwaysDismissedAnimation,
                linearTransition: true,
                child: child!,
              ),
            ),
    );
  }

  AnimationController get _gestureController => controller!;

  _MorphBackGestureController<T> _startPopGesture() {
    _followsGesture = true;
    if (_slides) {
      _startSlide();
    } else {
      _takeMeasurements(delayForSourceRoute: true);
    }
    return _MorphBackGestureController<T>(route: this);
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    // Provide DefaultTextStyle + IconTheme that the stripped `Material` was
    // supplying. Without these, Text falls back to the framework's debug
    // style (red text, yellow double underline) — visible mid-morph.
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: IconTheme.merge(
        data: _sourceIconTheme ?? const IconThemeData(),
        child: DefaultTextStyle(
          style: _sourceTextStyle ?? DefaultTextStyle.of(context).style,
          child: Align(
            alignment: Alignment.topLeft,
            child: AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[animation, _slidingListenable]),
              builder: (BuildContext context, Widget? child) {
                if (animation.isCompleted || _sliding.value) {
                  // Final layout — drop all the morphing scaffolding.
                  return SizedBox.expand(
                    child: Container(
                      // A square full-screen card has nothing to clip.
                      clipBehavior: _isSquare(openShape) ? Clip.none : Clip.antiAlias,
                      decoration: ShapeDecoration(color: openColor, shape: openShape, shadows: openShadows),
                      child: _openChild,
                    ),
                  );
                }

                final Animation<double> curvedAnimation = _curvedFor(animation);
                // An interrupted close retraces the opening, so nothing jumps.
                final bool closing =
                    _followsGesture || (animation.status == AnimationStatus.reverse && !_transitionWasInterrupted);
                final _Fades directed = closing ? _closeFades : _openFades;

                if (_reduceMotion) {
                  return _buildReducedMotion(curvedAnimation, animation, directed.still);
                }

                final bool bySize = sizeDriven || _followsGesture;
                final _Fades fades = bySize ? _sizeFades : directed;
                final Animation<double> fadeDriver = bySize ? curvedAnimation : animation;

                // Only the rect may follow a curve that overshoots.
                final double t = clampDouble(curvedAnimation.value, 0.0, 1.0);
                final Rect rect = _rectTween.transform(curvedAnimation.value)!;
                final double width = math.max(0.0, rect.width);
                final double height = math.max(0.0, rect.height);
                final ShapeBorder shape = _roundMidFlight(_shapeTween.transform(t)!, t);
                final List<BoxShadow>? currentShadows = _shadowsTween.transform(t);

                final Widget content = Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: _CardDecoration(
                    color: fades.color.transform(clampDouble(fadeDriver.value, 0.0, 1.0)),
                    shape: shape,
                    shadows: currentShadows,
                  ),
                  child: Stack(
                    fit: StackFit.passthrough,
                    children: <Widget>[
                      // Closed child fading out — laid out at its original size.
                      FittedBox(
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: _rectTween.begin!.width,
                          height: _rectTween.begin!.height,
                          child: (hideableKey.currentState?.isInTree ?? false)
                              ? null
                              : Padding(
                                  padding: _closedPadding,
                                  child: IgnorePointer(
                                    child: FadeTransition(
                                      opacity: _fadeFor(fades.tile, fadeDriver),
                                      child: _closedCopy,
                                    ),
                                  ),
                                ),
                        ),
                      ),

                      // Open child fading in — laid out at the destination size.
                      FittedBox(
                        fit: BoxFit.fitWidth,
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: _rectTween.end!.width,
                          height: _rectTween.end!.height,
                          child: Padding(
                            padding: openShape.dimensions,
                            child: FadeTransition(opacity: _fadeFor(fades.page, fadeDriver), child: _openChild),
                          ),
                        ),
                      ),
                    ],
                  ),
                );

                // 3D tilt — peaks at midpoint of the morph (sin(π·t) is 0 at
                // both endpoints, 1 at 0.5). Applied symmetrically on open and
                // close. Only constructed when peak rotation is non-zero so the
                // default flat morph doesn't pay for an extra Transform layer.
                final bool hasTilt = peakTiltY != 0.0 || peakTiltX != 0.0;
                final double tiltT = hasTilt ? math.sin(t * math.pi) : 0.0;

                return SizedBox.expand(
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      _buildScrim(curvedAnimation),
                      // Morph card.
                      Align(
                        alignment: Alignment.topLeft,
                        child: Transform.translate(
                          offset: Offset(rect.left, rect.top),
                          child: hasTilt
                              ? Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, tiltPerspective)
                                    ..rotateY(tiltT * peakTiltY)
                                    ..rotateX(tiltT * peakTiltX),
                                  child: SizedBox(width: width, height: height, child: content),
                                )
                              : SizedBox(width: width, height: height, child: content),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // Blurred + tinted layer behind the morph card. The BackdropFilter samples
  // the underlying screen; the ColoredBox child paints the scrim on top of the
  // blur.
  Widget _buildScrim(Animation<double> curvedAnimation) {
    final double t = clampDouble(curvedAnimation.value, 0.0, 1.0);
    final Color scrim = _scrimTween.transform(t)!;
    final double blurSigma = _blurTween.transform(t);
    // BackdropFilter has a real cost; only insert it once the blur is actually
    // visible (skip it at the very start/end of the animation when sigma
    // rounds to ~0).
    final bool hasBlur = blurSigma > 0.01;
    return Positioned.fill(
      child: IgnorePointer(
        child: hasBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: ColoredBox(color: scrim),
              )
            : ColoredBox(color: scrim),
      ),
    );
  }

  // Reduce Motion: no rect morph and no tilt. The closed copy stays put at the
  // source rect while the open content fades in full-screen over it (and out on
  // close), like iOS's reduced-motion app open.
  Widget _buildReducedMotion(
    Animation<double> curvedAnimation,
    Animation<double> animation,
    Animatable<double> closedOpacityTween,
  ) {
    final Rect source = _rectTween.begin!;
    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          _buildScrim(curvedAnimation),
          if (!(hideableKey.currentState?.isInTree ?? false))
            Align(
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: source.topLeft,
                child: SizedBox(
                  width: source.width,
                  height: source.height,
                  child: IgnorePointer(
                    child: FadeTransition(
                      opacity: _fadeFor(closedOpacityTween, animation),
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: _CardDecoration(
                          color: closedColor,
                          shape: _shapeTween.begin!,
                          shadows: _shadowsTween.transform(0),
                        ),
                        child: Padding(padding: _closedPadding, child: _closedCopy),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          FadeTransition(
            opacity: curvedAnimation,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: _CardDecoration(color: openColor, shape: openShape, shadows: openShadows),
              child: SizedBox(
                width: _rectTween.end!.width,
                height: _rectTween.end!.height,
                child: Padding(padding: openShape.dimensions, child: _openChild),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _isSquare(ShapeBorder shape) =>
      shape is RoundedRectangleBorder && shape.borderRadius == BorderRadius.zero && shape.side == BorderSide.none;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  bool get opaque => true;

  @override
  bool get barrierDismissible => false;

  @override
  String? get barrierLabel => null;
}

// A card that does not pad its child by the border: the morph lerps the border,
// so each child is instead padded by its own end's width.
class _CardDecoration extends ShapeDecoration {
  const _CardDecoration({super.color, required super.shape, super.shadows});

  @override
  EdgeInsetsGeometry get padding => EdgeInsets.zero;
}

class _ClampUnit extends Animatable<double> {
  const _ClampUnit();

  @override
  double transform(double t) => clampDouble(t, 0.0, 1.0);
}

// What fades when. Every sequence is a function of the animation value; the
// closing ones are written over closing progress p = 1 - t.
class _Fades {
  _Fades._({required this.tile, required this.page, required this.color, Animatable<double>? still})
    : still = still ?? ConstantTween<double>(1.0);

  factory _Fades.opening(ContainerTransitionType type, Color closed, Color middle, Color open) {
    switch (type) {
      case ContainerTransitionType.fade:
        return _Fades._(
          tile: _fadeOut(0.0, 0.2),
          page: _ramp(0.15, 0.4),
          color: ColorTween(begin: closed, end: open).chain(_ramp(0.2, 0.4)),
        );
      case ContainerTransitionType.fadeThrough:
        return _Fades._(
          tile: _fadeOut(0.0, 0.2),
          page: _ramp(0.2, 0.5),
          color: _through(closed, middle, open, 0.0, 0.35, 0.6),
          still: _fadeOut(0.0, 0.2),
        );
    }
  }

  factory _Fades.closing(ContainerTransitionType type, Color closed, Color middle, Color open) {
    final Animatable<double> p = Tween<double>(begin: 1.0, end: 0.0);
    switch (type) {
      case ContainerTransitionType.fade:
        return _Fades._(
          tile: _ramp(0.3, 0.5).chain(p),
          page: _fadeOut(0.1, 0.35).chain(p),
          color: ColorTween(begin: open, end: closed).chain(_ramp(0.15, 0.45)).chain(p),
        );
      case ContainerTransitionType.fadeThrough:
        return _Fades._(
          tile: _ramp(0.25, 0.55).chain(p),
          page: _fadeOut(0.0, 0.3).chain(p),
          color: _through(open, middle, closed, 0.1, 0.3, 0.5).chain(p),
          still: _fadeOut(0.0, 0.8),
        );
    }
  }

  // Over the card's size, the same both ways. The tile is gone before the page
  // appears, so nothing is ever printed twice.
  factory _Fades.bySize(Color closed, Color open) => _Fades._(
    tile: _fadeOut(0.0, 0.12),
    page: _ramp(0.12, 0.32),
    color: ColorTween(begin: closed, end: open).chain(_ramp(0.0, 0.15)),
  );

  // Opacity of the tile content and of the page, and the card's colour.
  final Animatable<double> tile;
  final Animatable<double> page;
  final Animatable<Color?> color;

  // Opacity of the static tile under Reduce Motion.
  final Animatable<double> still;

  // 0 up to [from], 1 from [to].
  static Animatable<double> _ramp(double from, double to) => CurveTween(curve: Interval(from, to));

  static Animatable<double> _fadeOut(double from, double to) =>
      Tween<double>(begin: 1.0, end: 0.0).chain(_ramp(from, to));

  // [a] to [b] over [start]–[turn], then to [c] by [end].
  static Animatable<Color?> _through(Color a, Color b, Color c, double start, double turn, double end) =>
      TweenSequence<Color?>(<TweenSequenceItem<Color?>>[
        if (start > 0) TweenSequenceItem<Color?>(tween: ConstantTween<Color?>(a), weight: start),
        TweenSequenceItem<Color?>(
          tween: ColorTween(begin: a, end: b),
          weight: turn - start,
        ),
        TweenSequenceItem<Color?>(
          tween: ColorTween(begin: b, end: c),
          weight: end - turn,
        ),
        TweenSequenceItem<Color?>(tween: ConstantTween<Color?>(c), weight: 1 - end),
      ]);
}

class _ShapeTween extends Tween<ShapeBorder?> {
  _ShapeTween({super.begin, super.end});

  @override
  ShapeBorder? lerp(double t) => ShapeBorder.lerp(_outlined(begin, end), _outlined(end, begin), t);

  // ShapeBorder lerps a missing side as black. Give it the other end's side,
  // invisible, so a light outline fades instead of darkening.
  static ShapeBorder? _outlined(ShapeBorder? shape, ShapeBorder? other) {
    if (shape is! OutlinedBorder || other is! OutlinedBorder) return shape;
    final BorderSide side = other.side;
    if (shape.side.style != BorderStyle.none || side.style == BorderStyle.none) return shape;
    return shape.copyWith(side: side.copyWith(color: side.color.withValues(alpha: 0), width: 0));
  }
}

class _ShadowsTween extends Tween<List<BoxShadow>?> {
  _ShadowsTween({super.begin, super.end});

  @override
  List<BoxShadow>? lerp(double t) {
    return BoxShadow.lerpList(begin, end, t);
  }
}
