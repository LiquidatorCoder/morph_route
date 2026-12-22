part of 'open_container.dart';

const double _kBackGestureWidth = 20.0;
const double _kMinFlingVelocity = 1.0;
const Duration _kDroppedSwipeDuration = Duration(milliseconds: 350);

bool get _hasBackEdge => defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

/// Marks the widget that a [MorphPage] with the same [tag] grows out of.
///
/// At rest it paints only its [child]: no container, clip, colour or shadow.
/// The `closed*` values describe the small end of the card while the morph is
/// in flight. The card is opaque all the way: [closedColor] fades to the page's
/// `openColor` over the first part of the growth. It does not open anything; the child's own tap handler navigates.
class MorphSource extends StatefulWidget {
  /// Creates a morph source.
  const MorphSource({
    super.key,
    required this.tag,
    this.closedColor,
    this.closedShape = const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(9999))),
    this.closedShadows,
    required this.child,
  });

  /// Links this widget to the [MorphPage] with an equal tag.
  final Object tag;

  /// Colour of the card at its small end. Null (the default) uses the page's
  /// `openColor`, so the card never shows what is behind it.
  final Color? closedColor;

  /// Shape of the card at its small end. The default is a pill: its corner
  /// radius is capped at half of the source's short side, so it shrinks
  /// steadily to the page's shape. Other [RoundedRectangleBorder] radii are
  /// capped the same way; other shapes are used as given (a [CircleBorder]
  /// is inscribed in the middle of the growing card and can cut off the child).
  final ShapeBorder closedShape;

  /// Shadows of the card at its small end.
  final List<BoxShadow>? closedShadows;

  /// The widget the page grows out of.
  final Widget child;

  @override
  State<MorphSource> createState() => _MorphSourceState();
}

class _MorphSourceState extends State<MorphSource> {
  static final List<_MorphSourceState> _mounted = <_MorphSourceState>[];

  final GlobalKey<_HideableState> _hideableKey = GlobalKey<_HideableState>();
  final GlobalKey _closedBuilderKey = GlobalKey();

  static _MorphSourceState? find(Object tag, BuildContext navigatorContext) {
    for (final _MorphSourceState source in _mounted.reversed) {
      if (source.widget.tag != tag || !source._isLaidOutBelow(navigatorContext)) continue;
      return source;
    }
    return null;
  }

  bool _isLaidOutBelow(BuildContext navigatorContext) {
    final RenderObject? render = context.findRenderObject();
    if (render is! RenderBox || !render.attached || !render.hasSize) return false;
    var isBelow = false;
    context.visitAncestorElements((Element ancestor) {
      isBelow = identical(ancestor, navigatorContext);
      return !isBelow;
    });
    return isBelow;
  }

  @override
  void initState() {
    super.initState();
    _mounted.add(this);
  }

  @override
  void dispose() {
    _mounted.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _Hideable(
      key: _hideableKey,
      child: Builder(key: _closedBuilderKey, builder: (BuildContext context) => widget.child),
    );
  }
}

/// What the iOS and macOS edge swipe does on a [MorphPage].
enum MorphSwipeBack {
  /// The card shrinks towards its [MorphSource] under the finger.
  morph,

  /// The whole page slides away under the finger like the native back swipe,
  /// with the screen below moving in behind it. A button or programmatic pop
  /// still plays the closing morph.
  slide,
}

/// A [Page] that opens its [child] as a morph out of the [MorphSource] with
/// the same [tag], for use with `Navigator.pages` or go_router.
///
/// When no matching source is on screen (a deep link, state restoration), the
/// page opens with the platform's normal transition instead. On iOS and macOS
/// an edge swipe drives the morph under the finger, or slides the page away
/// with [MorphSwipeBack.slide].
///
/// The `open*`, duration, scrim, blur and tilt values behave like the
/// same-named [OpenContainer] values. The fades and the colour follow the
/// card's size, so opening, closing and dragging look the same at the same size.
class MorphPage<T> extends Page<T> {
  /// Creates a page that morphs out of the [MorphSource] with the same [tag].
  const MorphPage({
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    required this.tag,
    required this.child,
    this.openColor = Colors.white,
    this.openShape = const RoundedRectangleBorder(),
    this.openShadows,
    this.transitionDuration = const Duration(milliseconds: 460),
    this.reverseTransitionDuration = const Duration(milliseconds: 340),
    this.scrimColor = Colors.transparent,
    this.openBlurSigma = 0.0,
    this.peakTiltY = 0.0,
    this.peakTiltX = 0.0,
    this.tiltPerspective = 0.0015,
    this.swipeBack = MorphSwipeBack.morph,
  });

  /// Links this page to the [MorphSource] with an equal tag.
  final Object tag;

  /// The screen this page shows.
  final Widget child;

  /// Colour of the card when open.
  final Color openColor;

  /// Shape of the card when open.
  final ShapeBorder openShape;

  /// Shadows of the card when open.
  final List<BoxShadow>? openShadows;

  /// Duration of the opening morph.
  final Duration transitionDuration;

  /// Duration of the closing morph.
  final Duration reverseTransitionDuration;

  /// Colour washed over the screen during the transition.
  final Color scrimColor;

  /// Gaussian blur sigma applied to the underlying screen when fully open.
  final double openBlurSigma;

  /// Peak Y-axis rotation (radians) of the card mid-flight.
  final double peakTiltY;

  /// Peak X-axis rotation (radians) of the card mid-flight.
  final double peakTiltX;

  /// Perspective used when either tilt is non-zero.
  final double tiltPerspective;

  /// What the edge swipe does on iOS and macOS. Ignored when no source is on
  /// screen.
  final MorphSwipeBack swipeBack;

  @override
  Route<T> createRoute(BuildContext context) {
    final _MorphSourceState? source = _MorphSourceState.find(tag, context);
    if (source == null) return _PlainMorphPageRoute<T>(this);
    return _MorphPageRoute.create<T>(this, source);
  }
}

class _PlainMorphPageRoute<T> extends PageRoute<T> with MaterialRouteTransitionMixin<T> {
  _PlainMorphPageRoute(MorphPage<T> page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as MorphPage<T>).child;

  @override
  bool get maintainState => true;
}

class _MorphPageRoute<T> extends _OpenContainerRoute<T> {
  _MorphPageRoute._({required MorphPage<T> page, required _MorphSourceState source, required super.openBuilder})
    : _closedShape = source.widget.closedShape,
      super(
        closedColor: source.widget.closedColor ?? page.openColor,
        openColor: page.openColor,
        middleColor: page.openColor,
        closedShape: source.widget.closedShape,
        openShape: page.openShape,
        closedBuilder: _closedBuilderOf(source.widget.child),
        hideableKey: source._hideableKey,
        closedBuilderKey: source._closedBuilderKey,
        transitionDuration: page.transitionDuration,
        reverseTransitionDuration: page.reverseTransitionDuration,
        transitionType: ContainerTransitionType.fade,
        routeSettings: page,
        closedShadows: source.widget.closedShadows,
        openShadows: page.openShadows,
        scrimColor: page.scrimColor,
        closedBlurSigma: 0.0,
        openBlurSigma: page.openBlurSigma,
        peakTiltY: page.peakTiltY,
        peakTiltX: page.peakTiltX,
        tiltPerspective: page.tiltPerspective,
        sizeDriven: true,
      );

  final ShapeBorder _closedShape;

  static _MorphPageRoute<T> create<T>(MorphPage<T> page, _MorphSourceState source) {
    late final _MorphPageRoute<T> route;
    route = _MorphPageRoute<T>._(
      page: page,
      source: source,
      openBuilder: (BuildContext context, CloseContainerActionCallback<T> action) =>
          (route.settings as MorphPage<T>).child,
    );
    return route;
  }

  static CloseContainerBuilder _closedBuilderOf(Widget child) =>
      (BuildContext context, VoidCallback action) => child;

  @override
  void _didMeasureSource(Size size) {
    final ShapeBorder shape = _closedShape;
    if (shape is! RoundedRectangleBorder) {
      _shapeTween.begin = shape;
      return;
    }
    final BorderRadius radius = shape.borderRadius.resolve(Directionality.of(hideableKey.currentContext!));
    final double cap = size.shortestSide / 2;
    Radius capped(Radius r) => Radius.elliptical(math.min(r.x, cap), math.min(r.y, cap));
    _shapeTween.begin = RoundedRectangleBorder(
      side: shape.side,
      borderRadius: BorderRadius.only(
        topLeft: capped(radius.topLeft),
        topRight: capped(radius.topRight),
        bottomLeft: capped(radius.bottomLeft),
        bottomRight: capped(radius.bottomRight),
      ),
    );
  }

  bool get _slides => _hasBackEdge && (settings as MorphPage<T>).swipeBack == MorphSwipeBack.slide;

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
      valueListenable: _sliding,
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
  void didAdd() {
    _attachToSource();
    super.didAdd();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    _openChild = _createOpenChild();
    return super.buildPage(context, animation, secondaryAnimation);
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
              valueListenable: _sliding,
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

  AnimationController get gestureController => controller!;

  _MorphBackGestureController<T> _startPopGesture() {
    _followsGesture = true;
    if (_slides) {
      _startSlide();
    } else {
      _takeMeasurements(delayForSourceRoute: true);
    }
    return _MorphBackGestureController<T>(route: this);
  }
}

class _MorphBackGestureDetector<T> extends StatefulWidget {
  const _MorphBackGestureDetector({required this.route, required this.child});

  final _MorphPageRoute<T> route;
  final Widget child;

  @override
  State<_MorphBackGestureDetector<T>> createState() => _MorphBackGestureDetectorState<T>();
}

class _MorphBackGestureDetectorState<T> extends State<_MorphBackGestureDetector<T>> {
  _MorphBackGestureController<T>? _controller;

  late final HorizontalDragGestureRecognizer _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
    ..onStart = _handleDragStart
    ..onUpdate = _handleDragUpdate
    ..onEnd = _handleDragEnd
    ..onCancel = _handleDragCancel;

  @override
  void dispose() {
    _recognizer.dispose();
    final _MorphBackGestureController<T>? dragging = _controller;
    if (dragging != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => dragging.abandon());
      _controller = null;
    }
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    _controller = widget.route._startPopGesture();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _controller?.dragUpdate(_toLogical(details.primaryDelta! / context.size!.width));
  }

  void _handleDragEnd(DragEndDetails details) {
    _controller?.dragEnd(_toLogical(details.velocity.pixelsPerSecond.dx / context.size!.width));
    _controller = null;
  }

  void _handleDragCancel() {
    _controller?.dragEnd(0.0);
    _controller = null;
  }

  void _handlePointerDown(PointerDownEvent event) {
    final _MorphPageRoute<T> route = widget.route;
    if (route.isCurrent && route.popGestureEnabled && !route.navigator!.userGestureInProgress) {
      _recognizer.addPointer(event);
    }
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
        if (_hasBackEdge)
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
      controller = route.gestureController {
    navigator.didStartUserGesture();
  }

  final _MorphPageRoute<T> route;
  final NavigatorState navigator;
  final AnimationController controller;

  void dragUpdate(double delta) {
    if (!route.isActive) return;
    controller.value = (controller.value - delta).clamp(0.01, 0.999);
  }

  void dragEnd(double velocity) {
    const Curve curve = Curves.fastEaseInToSlowEaseOut;
    final bool isCurrent = route.isCurrent;
    final bool settleOpen;
    if (!isCurrent) {
      settleOpen = route.isActive;
    } else if (velocity.abs() >= _kMinFlingVelocity) {
      settleOpen = velocity <= 0;
    } else {
      settleOpen = controller.value > 0.5;
    }

    if (settleOpen) {
      controller.animateTo(1.0, duration: _kDroppedSwipeDuration, curve: curve);
    } else {
      if (isCurrent) navigator.pop();
      if (controller.isAnimating) {
        controller.animateBack(0.0, duration: _kDroppedSwipeDuration, curve: curve);
      }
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
    if (route.isActive && controller.isCompleted) route._endSlide();
    route._followsGesture = false;
    navigator.didStopUserGesture();
  }
}
