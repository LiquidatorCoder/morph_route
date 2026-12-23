part of 'open_container.dart';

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
      if (source.widget.tag != tag || source._isOwned || !source._isShownBelow(navigatorContext)) continue;
      return source;
    }
    return null;
  }

  // A live route has the source hidden or replaced; sharing it would duplicate
  // its GlobalKeys.
  bool get _isOwned {
    final _HideableState? hideable = _hideableKey.currentState;
    return hideable != null && (!hideable.isVisible || !hideable.isInTree);
  }

  // Laid out under the navigator, not in a hidden IndexedStack or Visibility
  // branch, and at least partly visible.
  bool _isShownBelow(BuildContext navigatorContext) {
    final RenderObject? render = context.findRenderObject();
    if (render is! RenderBox || !render.attached || !render.hasSize) return false;
    var isBelow = false;
    context.visitAncestorElements((Element ancestor) {
      isBelow = identical(ancestor, navigatorContext);
      return !isBelow;
    });
    if (!isBelow || !Visibility.of(context)) return false;
    final RenderObject? navigator = navigatorContext.findRenderObject();
    if (navigator is! RenderBox || !navigator.hasSize) return true;
    Rect visible = MatrixUtils.transformRect(morphTransformTo(render, navigator), Offset.zero & render.size);
    if (!visible.isFinite) return false;
    visible = visible.intersect(Offset.zero & navigator.size);
    // Scrolled out of an inner viewport it can still be laid out on screen.
    for (RenderObject child = render; child != navigator && child.parent != null; child = child.parent!) {
      final RenderObject parent = child.parent!;
      final Rect? clip = parent.describeApproximatePaintClip(child);
      if (clip != null) {
        visible = visible.intersect(MatrixUtils.transformRect(morphTransformTo(parent, navigator), clip));
      }
    }
    return !visible.isEmpty;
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

/// What the back gesture does on a morph route: the iOS and macOS edge swipe,
/// or Android predictive back.
enum MorphSwipeBack {
  /// The card shrinks towards its source under the finger. Android predictive
  /// back shrinks it part of the way as a preview.
  morph,

  /// The whole page slides away under the finger like the native back swipe,
  /// with the screen below moving in behind it. A button or programmatic pop
  /// still plays the closing morph. On Android this acts as [morph].
  slide,

  /// No interactive back: no edge swipe, and Android back pops without a
  /// preview.
  none,
}

/// A [Page] that opens its [child] as a morph out of the [MorphSource] with
/// the same [tag], for use with `Navigator.pages` or go_router.
///
/// When no matching source is on screen (a deep link, state restoration, a
/// hidden tab), the page opens with the platform's normal transition instead.
/// On iOS and macOS an edge swipe drives the morph under the finger, or slides
/// the page away with [MorphSwipeBack.slide]; on Android predictive back
/// previews the close.
///
/// The `open*`, duration, scrim, blur and tilt values behave like the
/// same-named [OpenContainer] values. The fades and the colour follow the
/// card's size, so opening, closing and dragging look the same at the same
/// size, and the source's content is gone before the page fades in.
class MorphPage<T> extends Page<T> {
  /// Creates a page that morphs out of the [MorphSource] with the same [tag].
  const MorphPage({
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
    required this.tag,
    required this.child,
    this.openColor = const Color(0xFFFFFFFF),
    this.openShape = const RoundedRectangleBorder(),
    this.openShadows,
    this.transitionDuration = const Duration(milliseconds: 460),
    this.reverseTransitionDuration = const Duration(milliseconds: 340),
    this.scrimColor = const Color(0x00000000),
    this.openBlurSigma = 0.0,
    this.peakTiltY = 0.0,
    this.peakTiltX = 0.0,
    this.tiltPerspective = 0.0015,
    this.swipeBack = MorphSwipeBack.morph,
    this.curve = Curves.fastOutSlowIn,
    this.reverseCurve,
    this.peakCornerRadius = 0.0,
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

  /// What the back gesture does (see [MorphSwipeBack]). Ignored when no source
  /// is on screen.
  final MorphSwipeBack swipeBack;

  /// Curve of the opening morph.
  final Curve curve;

  /// Curve of the closing morph. Null (the default) uses [curve] flipped.
  final Curve? reverseCurve;

  /// Smallest corner radius of the card mid-flight (see
  /// [OpenContainer.peakCornerRadius]).
  final double peakCornerRadius;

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
        curve: page.curve,
        reverseCurve: page.reverseCurve,
        peakCornerRadius: page.peakCornerRadius,
        swipeBack: page.swipeBack,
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

  // A MorphSource draws no card at rest, so its child has the whole box.
  @override
  EdgeInsetsGeometry get _closedPadding => EdgeInsets.zero;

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

  // Read live, so a page update takes effect.
  @override
  MorphSwipeBack get swipeBack => (settings as MorphPage<T>).swipeBack;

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
}
