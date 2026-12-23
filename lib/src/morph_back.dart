part of 'open_container.dart';

const double _kBackGestureWidth = 20.0;
const double _kMinFlingVelocity = 1.0;

// How much of the morph Android predictive back previews.
const double _kPredictiveBackExtent = 0.35;

// Critically damped; settles in about 350 ms.
final SpringDescription _kBackSpring = SpringDescription.withDampingRatio(mass: 1.0, stiffness: 400.0);
const Tolerance _kBackTolerance = Tolerance(distance: 0.005, velocity: 0.1);

bool get _hasBackEdge => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

// The edge swipe (iOS, macOS) and predictive back (Android) of a morph route.
class _MorphBackGestureDetector<T> extends StatefulWidget {
  const _MorphBackGestureDetector({required this.route, required this.child});

  final _OpenContainerRoute<T> route;
  final Widget child;

  @override
  State<_MorphBackGestureDetector<T>> createState() => _MorphBackGestureDetectorState<T>();
}

class _MorphBackGestureDetectorState<T> extends State<_MorphBackGestureDetector<T>> with WidgetsBindingObserver {
  // The gesture under the finger, and the one still springing after release.
  _MorphBackGestureController<T>? _controller;
  _MorphBackGestureController<T>? _released;

  late final HorizontalDragGestureRecognizer _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
    ..onStart = _handleDragStart
    ..onUpdate = _handleDragUpdate
    ..onEnd = _handleDragEnd
    ..onCancel = _handleDragCancel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recognizer.dispose();
    // A route removed under a gesture or a spring must still end the
    // navigator's user gesture.
    final List<_MorphBackGestureController<T>?> open = <_MorphBackGestureController<T>?>[_controller, _released];
    _controller = null;
    _released = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final _MorphBackGestureController<T>? gesture in open) {
        gesture?.abandon();
      }
    });
    super.dispose();
  }

  bool get _canStart {
    final _OpenContainerRoute<T> route = widget.route;
    return route.swipeBack != MorphSwipeBack.none &&
        _controller == null &&
        route.isCurrent &&
        route.popGestureEnabled &&
        !route.navigator!.userGestureInProgress;
  }

  // Predictive back is not hit tested: make sure no hidden tab or enclosing
  // route is the one the system back belongs to.
  bool get _ownsSystemBack {
    if (!Visibility.of(context)) return false;
    BuildContext navigator = widget.route.navigator!.context;
    while (true) {
      final ModalRoute<Object?>? outer = ModalRoute.of(navigator);
      if (outer == null) return true;
      if (!outer.isCurrent || !(outer.isFirst || outer.popDisposition == RoutePopDisposition.doNotPop)) return false;
      navigator = outer.navigator!.context;
    }
  }

  void _release({required bool open, double velocity = 0.0}) {
    final _MorphBackGestureController<T>? gesture = _controller;
    if (gesture == null) return;
    _controller = null;
    _released = gesture;
    gesture.settle(open: open, velocity: velocity);
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_canStart || !_ownsSystemBack) return false;
    _controller = widget.route._startPopGesture()..preview(backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) => _controller?.preview(backEvent.progress);

  @override
  void handleCommitBackGesture() => _release(open: false);

  @override
  void handleCancelBackGesture() => _release(open: true);

  void _handleDragStart(DragStartDetails details) {
    if (_controller == null) _controller = widget.route._startPopGesture();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _controller?.dragUpdate(_toLogical(details.primaryDelta! / context.size!.width));
  }

  void _handleDragEnd(DragEndDetails details) {
    final double velocity = _toLogical(details.velocity.pixelsPerSecond.dx / context.size!.width);
    final bool fling = velocity.abs() >= _kMinFlingVelocity;
    _release(open: fling ? velocity <= 0 : (_controller?.value ?? 1.0) > 0.5, velocity: velocity);
  }

  void _handleDragCancel() => _release(open: (_controller?.value ?? 1.0) > 0.5);

  void _handlePointerDown(PointerDownEvent event) {
    if (_canStart) _recognizer.addPointer(event);
  }

  double _toLogical(double value) => Directionality.of(context) == TextDirection.rtl ? -value : value;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double startPadding = Directionality.of(context) == TextDirection.rtl ? padding.right : padding.left;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        widget.child,
        if (_hasBackEdge && widget.route.swipeBack != MorphSwipeBack.none)
          PositionedDirectional(
            start: 0.0,
            width: math.max(startPadding, _kBackGestureWidth),
            top: 0.0,
            bottom: 0.0,
            child: Listener(onPointerDown: _handlePointerDown, behavior: HitTestBehavior.translucent),
          ),
      ],
    );
  }
}

class _MorphBackGestureController<T> {
  _MorphBackGestureController({required this.route})
    : navigator = route.navigator!,
      controller = route._gestureController {
    navigator.didStartUserGesture();
  }

  final _OpenContainerRoute<T> route;
  final NavigatorState navigator;
  final AnimationController controller;
  bool _finished = false;

  double get value => controller.value;

  // Stays short of 0 and 1: reaching either would end the transition.
  void _seek(double target) {
    if (!route.isActive) return;
    controller.value = clampDouble(target, 0.01, 0.999);
  }

  void dragUpdate(double delta) => _seek(controller.value - delta);

  void preview(double progress) =>
      _seek(1.0 - _kPredictiveBackExtent * Curves.easeOut.transform(clampDouble(progress, 0.0, 1.0)));

  /// Springs open or pops. [velocity] is in pages per second towards closed.
  void settle({required bool open, required double velocity}) {
    final bool isCurrent = route.isCurrent;
    // Covered or popped from code meanwhile: follow the route.
    var stayOpen = isCurrent ? open : route.isActive;
    if (!stayOpen && isCurrent) {
      navigator.pop();
      // The pop was handled inside the route (local history).
      stayOpen = route.isCurrent;
    }

    SpringSimulation spring(double target) => SpringSimulation(
      _kBackSpring,
      controller.value,
      target,
      -velocity,
      snapToEnd: true,
      tolerance: _kBackTolerance,
    );

    if (stayOpen) {
      controller.animateWith(spring(1.0));
    } else if (controller.isAnimating) {
      controller.animateBackWith(spring(0.0));
    }

    if (controller.isAnimating) {
      late AnimationStatusListener onStatus;
      onStatus = (AnimationStatus status) {
        if (status != AnimationStatus.completed && status != AnimationStatus.dismissed) return;
        controller.removeStatusListener(onStatus);
        _finish();
      };
      controller.addStatusListener(onStatus);
    } else {
      _finish();
    }
  }

  void abandon() {
    if (navigator.mounted) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    if (route.isActive && controller.isCompleted) route._endSlide();
    route._followsGesture = false;
    navigator.didStopUserGesture();
  }
}
