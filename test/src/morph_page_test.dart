import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morph_route/morph_route.dart';

const _sourceKey = Key('source');
const _closeKey = Key('close');
const _detailKey = Key('detail');
const _tag = 'search';
const _pageKey = ValueKey<String>('morph-page');
const _sourceSize = Size(100, 50);
const _viewSize = Size(800, 600);

class _Harness {
  _Harness({
    this.pageChild,
    this.pageTag = _tag,
    this.nested = false,
    this.transitionDelegate = const DefaultTransitionDelegate<dynamic>(),
    this.recede = false,
    this.swipeBack = MorphSwipeBack.morph,
    this.textDirection = TextDirection.ltr,
  });

  Widget? pageChild;
  final Object pageTag;
  final bool nested;
  final TransitionDelegate<dynamic> transitionDelegate;
  final bool recede;
  final MorphSwipeBack swipeBack;
  final TextDirection textDirection;

  final ValueNotifier<bool> pageOpen = ValueNotifier<bool>(false);
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  final List<Page<dynamic>> removed = <Page<dynamic>>[];

  Widget get _source => MorphSource(
    tag: _tag,
    child: GestureDetector(
      onTap: () => pageOpen.value = true,
      child: const SizedBox(
        key: _sourceKey,
        width: 100,
        height: 50,
        child: ColoredBox(color: Colors.blue),
      ),
    ),
  );

  Widget get _home {
    final Widget body = Align(alignment: const Alignment(0.8, 0.2), child: _source);
    final Widget content = nested
        ? Padding(
            padding: const EdgeInsets.only(top: 120, left: 40),
            child: Navigator(onGenerateRoute: (settings) => MaterialPageRoute<void>(builder: (_) => body)),
          )
        : body;
    return Scaffold(body: recede ? MorphRecede(scaleFloor: 0.8, child: content) : content);
  }

  Widget get _detail => Builder(
    builder: (context) {
      return pageChild ??
          Stack(
            children: [
              const SizedBox.expand(key: _detailKey),
              Center(
                child: GestureDetector(
                  key: _closeKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(),
                  child: const SizedBox(width: 80, height: 40),
                ),
              ),
            ],
          );
    },
  );

  Widget get app => MaterialApp(
    builder: (context, child) => Directionality(textDirection: textDirection, child: child!),
    home: ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[pageOpen, revision]),
      builder: (context, _) {
        final open = pageOpen.value;
        return Navigator(
          transitionDelegate: transitionDelegate,
          pages: <Page<dynamic>>[
            MaterialPage<void>(key: const ValueKey('home'), child: _home),
            if (open)
              MorphPage<void>(
                key: _pageKey,
                tag: pageTag,
                transitionDuration: _duration,
                swipeBack: swipeBack,
                child: _detail,
              ),
          ],
          onDidRemovePage: (page) {
            removed.add(page);
            pageOpen.value = false;
          },
        );
      },
    ),
  );

  static const Duration _duration = Duration(milliseconds: 400);
}

Rect _lerpRect(Rect a, Rect b, double t) => Rect.lerp(a, b, t)!;

void _expectRect(Rect actual, Rect expected, {double tolerance = 1.0, bool skipHeight = false}) {
  expect(actual.left, closeTo(expected.left, tolerance), reason: '$actual vs $expected');
  expect(actual.top, closeTo(expected.top, tolerance), reason: '$actual vs $expected');
  expect(actual.width, closeTo(expected.width, tolerance), reason: '$actual vs $expected');
  if (!skipHeight) expect(actual.height, closeTo(expected.height, tolerance), reason: '$actual vs $expected');
}

void iosTest(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, body, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

void main() {
  setUp(() => OpenContainer.activeProgress.value = 0);

  Future<void> useView(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _viewSize;
    addTearDown(tester.view.reset);
  }

  Rect sourceRect(WidgetTester tester) => tester.getRect(find.byKey(_sourceKey));

  bool sourceVisible(WidgetTester tester) {
    return tester
        .widget<Visibility>(
          find.descendant(
            of: find.byType(MorphSource, skipOffstage: false),
            matching: find.byType(Visibility, skipOffstage: false),
            skipOffstage: false,
          ),
        )
        .visible;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(_sourceKey));
    await tester.pumpAndSettle();
  }

  testWidgets('push: starts at the source rect, ends full screen, source hidden until pop', (tester) async {
    await useView(tester);
    final harness = _Harness();
    await tester.pumpWidget(harness.app);
    final home = sourceRect(tester);

    await tester.tap(find.byKey(_sourceKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    _expectRect(sourceRect(tester), home, tolerance: 12, skipHeight: true);
    expect(sourceRect(tester).width, lessThan(home.width * 2));

    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(_detailKey)), Offset.zero & _viewSize);
    expect(sourceVisible(tester), isFalse);

    await tester.tap(find.byKey(_closeKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_detailKey), findsNothing);
    expect(sourceVisible(tester), isTrue);
    expect(harness.removed.single.key, _pageKey);
  });

  testWidgets('MorphSource adds no decoration at rest', (tester) async {
    await useView(tester);
    final harness = _Harness();
    await tester.pumpWidget(harness.app);

    final source = find.byType(MorphSource);
    expect(
      find.descendant(
        of: source,
        matching: find.byWidgetPredicate(
          (w) => w is DecoratedBox || w is ClipPath || w is ClipRRect || w is PhysicalModel,
        ),
      ),
      findsNothing,
    );
    expect(tester.getSize(source), _sourceSize);
    expect(tester.getRect(source), sourceRect(tester));
  });

  for (final recede in <bool>[false, true]) {
    testWidgets('pop by button lands on the source rect (recede: $recede)', (tester) async {
      await useView(tester);
      final harness = _Harness(recede: recede);
      await tester.pumpWidget(harness.app);
      await open(tester);

      await tester.tap(find.byKey(_closeKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 336));
      expect(OpenContainer.activeProgress.value, greaterThan(0));
      final last = tester.getRect(find.byKey(_sourceKey));
      await tester.pumpAndSettle();
      _expectRect(last, tester.getRect(find.byKey(_sourceKey)), tolerance: 2, skipHeight: true);
    });
  }

  testWidgets('no matching source: opens and pops with a normal route', (tester) async {
    await useView(tester);
    final harness = _Harness(pageTag: 'other');
    await tester.pumpWidget(harness.app);

    await open(tester);
    expect(find.byKey(_detailKey), findsOneWidget);
    await tester.tap(find.byKey(_closeKey));
    await tester.pumpAndSettle();

    expect(find.byKey(_detailKey), findsNothing);
    expect(tester.takeException(), isNull);
    expect(harness.removed, hasLength(1));
  });

  testWidgets('page update with the same key shows the new child and keeps its State', (tester) async {
    await useView(tester);
    final harness = _Harness(pageChild: const _Stateful(label: 'one'));
    await tester.pumpWidget(harness.app);
    await open(tester);
    expect(find.text('one'), findsOneWidget);
    tester.state<_StatefulState>(find.byType(_Stateful)).counter = 7;

    harness.pageChild = const _Stateful(label: 'two');
    harness.revision.value++;
    await tester.pump();
    await tester.pump();

    expect(find.text('two'), findsOneWidget);
    expect(find.text('one'), findsNothing);
    expect(tester.state<_StatefulState>(find.byType(_Stateful)).counter, 7);
  });

  group('edge swipe', () {
    Future<TestGesture> startSwipe(WidgetTester tester) async {
      final gesture = await tester.startGesture(const Offset(4, 300));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      return gesture;
    }

    iosTest('card follows the finger; releasing past half pops and removes the page', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      final home = sourceRect(tester);
      await open(tester);

      final gesture = await startSwipe(tester);
      await gesture.moveBy(const Offset(370, 0));
      await tester.pump();

      final progress = OpenContainer.activeProgress.value;
      expect(progress, closeTo(0.5, 0.06));
      _expectRect(
        tester.getRect(find.byKey(_sourceKey)),
        _lerpRect(home, Offset.zero & _viewSize, progress),
        tolerance: 2,
        skipHeight: true,
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_detailKey), findsNothing);
      expect(harness.removed.single.key, _pageKey);
      expect(sourceVisible(tester), isTrue);
      expect(OpenContainer.activeProgress.value, 0);
    });

    iosTest('releasing before half returns to full screen with the source still hidden', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await startSwipe(tester);
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(OpenContainer.activeProgress.value, lessThan(1));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.getRect(find.byKey(_detailKey)), Offset.zero & _viewSize);
      expect(harness.removed, isEmpty);
      expect(sourceVisible(tester), isFalse);
      expect(OpenContainer.activeProgress.value, 1);
      expect(tester.takeException(), isNull);
    });

    iosTest('a fling pops', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      await tester.flingFrom(const Offset(4, 300), const Offset(150, 0), 2000);
      await tester.pumpAndSettle();

      expect(harness.removed.single.key, _pageKey);
      expect(find.byKey(_detailKey), findsNothing);
    });

    iosTest('no jump at the moment of release', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await startSwipe(tester);
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      final before = tester.getRect(find.byKey(_sourceKey));
      await gesture.up();
      await tester.pump();
      final after = tester.getRect(find.byKey(_sourceKey));
      await tester.pump(const Duration(milliseconds: 16));
      final next = tester.getRect(find.byKey(_sourceKey));

      expect((after.left - before.left).abs(), lessThan(40));
      expect((next.left - after.left).abs(), lessThan(40));
      await tester.pumpAndSettle();
    });

    testWidgets('no swipe on Android', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await startSwipe(tester);
      await gesture.moveBy(const Offset(400, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.removed, isEmpty);
      expect(find.byKey(_detailKey), findsOneWidget);
    });

    iosTest('no swipe with PopScope(canPop: false)', (tester) async {
      await useView(tester);
      final harness = _Harness(
        pageChild: const PopScope(canPop: false, child: SizedBox.expand(key: _detailKey)),
      );
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await startSwipe(tester);
      await gesture.moveBy(const Offset(400, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.removed, isEmpty);
      expect(find.byKey(_detailKey), findsOneWidget);
    });
  });

  group('edge swipe (slide)', () {
    final full = Offset.zero & _viewSize;

    Rect detailRect(WidgetTester tester) => tester.getRect(find.byKey(_detailKey));

    void expectFullSize(Rect rect) => _expectRect(rect, rect.topLeft & _viewSize, tolerance: 0.01);

    Future<_Harness> openSlide(WidgetTester tester, {_Harness? harness}) async {
      await useView(tester);
      final h = harness ?? _Harness(swipeBack: MorphSwipeBack.slide);
      await tester.pumpWidget(h.app);
      await open(tester);
      return h;
    }

    Future<TestGesture> drag(WidgetTester tester, double dx, {bool rtl = false}) async {
      final sign = rtl ? -1.0 : 1.0;
      final gesture = await tester.startGesture(Offset(rtl ? _viewSize.width - 4 : 4, 300));
      await gesture.moveBy(Offset(30 * sign, 0));
      await tester.pump();
      await gesture.moveBy(Offset(dx * sign, 0));
      await tester.pump();
      return gesture;
    }

    void popProgrammatically(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).last).pop();

    Future<void> expectSlidesOut(WidgetTester tester) async {
      var lastLeft = detailRect(tester).left;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.byKey(_detailKey).evaluate().isEmpty) break;
        final rect = detailRect(tester);
        expectFullSize(rect);
        expect(rect.top, 0);
        expect(rect.left, greaterThanOrEqualTo(lastLeft - 0.01));
        expect(find.byKey(_sourceKey), findsOneWidget);
        lastLeft = rect.left;
      }
      await tester.pumpAndSettle();
      expect(find.byKey(_detailKey), findsNothing);
    }

    iosTest('page slides full size, the screen below parallaxes, the source shows', (tester) async {
      await useView(tester);
      final harness = _Harness(swipeBack: MorphSwipeBack.slide, recede: true);
      await tester.pumpWidget(harness.app);
      final home = sourceRect(tester);
      await open(tester);

      final gesture = await drag(tester, 100);
      final first = detailRect(tester);
      expectFullSize(first);
      expect(first.left, greaterThan(50));
      await gesture.moveBy(const Offset(300, 0));
      await tester.pump();
      final rect = detailRect(tester);
      expectFullSize(rect);
      expect(rect.left, closeTo(first.left + 300, 0.01));

      final value = 1 - rect.left / _viewSize.width;
      expect(find.byKey(_sourceKey), findsOneWidget);
      expect(sourceVisible(tester), isTrue);
      expect(OpenContainer.activeProgress.value, 0);
      _expectRect(sourceRect(tester), home.shift(Offset(-_viewSize.width / 3 * value, 0)));

      await gesture.up();
      await expectSlidesOut(tester);
      expect(harness.removed.single.key, _pageKey);
      expect(sourceVisible(tester), isTrue);
      expect(sourceRect(tester), home);
      expect(OpenContainer.activeProgress.value, 0);
      expect(tester.takeException(), isNull);
    });

    iosTest('a fling pops, again after reopening', (tester) async {
      final harness = await openSlide(tester);
      for (var i = 0; i < 2; i++) {
        if (i > 0) await open(tester);
        await tester.flingFrom(const Offset(4, 300), const Offset(150, 0), 2000);
        await tester.pump();
        await expectSlidesOut(tester);
      }
      expect(harness.removed, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    for (final slide in <bool>[true, false]) {
      iosTest('the transition kept by the screen below mounts after the page is gone (slide: $slide)', (tester) async {
        await openSlide(tester);
        if (slide) {
          await tester.flingFrom(const Offset(4, 300), const Offset(150, 0), 2000);
        } else {
          popProgrammatically(tester);
        }
        await tester.pumpAndSettle();
        expect(find.byKey(_detailKey), findsNothing);
        final kept = ModalRoute.of(tester.element(find.byKey(_sourceKey)))!.receivedTransition!;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) =>
                  kept(context, kAlwaysCompleteAnimation, kAlwaysDismissedAnimation, false, const SizedBox())!,
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      });
    }

    for (final distance in <double>[0, 100]) {
      iosTest('cancel after ${distance}px hides the source again and a later pop morphs', (tester) async {
        await useView(tester);
        final harness = _Harness(swipeBack: MorphSwipeBack.slide);
        await tester.pumpWidget(harness.app);
        final home = sourceRect(tester);
        await open(tester);

        final gesture = await drag(tester, distance);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(detailRect(tester), full);
        expect(harness.removed, isEmpty);
        expect(sourceVisible(tester), isFalse);
        expect(OpenContainer.activeProgress.value, 1);

        popProgrammatically(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 170));
        expect(detailRect(tester).width, lessThan(_viewSize.width));
        expect(OpenContainer.activeProgress.value, inExclusiveRange(0, 1));
        await tester.pump(const Duration(milliseconds: 166));
        _expectRect(sourceRect(tester), home, tolerance: 2, skipHeight: true);
        await tester.pumpAndSettle();
        expect(sourceVisible(tester), isTrue);
        expect(OpenContainer.activeProgress.value, 0);
        expect(tester.takeException(), isNull);
      });
    }

    iosTest('the page State survives drag, cancel and settle', (tester) async {
      await openSlide(
        tester,
        harness: _Harness(
          swipeBack: MorphSwipeBack.slide,
          pageChild: const _Stateful(label: 'one'),
        ),
      );
      final state = tester.state<_StatefulState>(find.byType(_Stateful));

      final gesture = await drag(tester, 100);
      expect(tester.state<_StatefulState>(find.byType(_Stateful)), same(state));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.state<_StatefulState>(find.byType(_Stateful)), same(state));
    });

    iosTest('programmatic pop while dragging keeps sliding', (tester) async {
      final harness = await openSlide(tester);
      final gesture = await drag(tester, 200);

      popProgrammatically(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(-100, 0));
      await expectSlidesOut(tester);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(harness.removed.single.key, _pageKey);
      expect(sourceVisible(tester), isTrue);
      expect(OpenContainer.activeProgress.value, 0);
      expect(tester.state<NavigatorState>(find.byType(Navigator).last).userGestureInProgress, isFalse);
      expect(tester.takeException(), isNull);
    });

    iosTest('route removed mid-drag: screen below is back in place', (tester) async {
      await useView(tester);
      final harness = _Harness(swipeBack: MorphSwipeBack.slide, transitionDelegate: const _AddWithoutTransition());
      await tester.pumpWidget(harness.app);
      final home = sourceRect(tester);
      harness.pageOpen.value = true;
      await tester.pumpAndSettle();
      final gesture = await drag(tester, 200);

      harness.pageOpen.value = false;
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(_detailKey), findsNothing);
      expect(sourceVisible(tester), isTrue);
      expect(sourceRect(tester), home);
      expect(OpenContainer.activeProgress.value, 0);
      expect(tester.state<NavigatorState>(find.byType(Navigator).last).userGestureInProgress, isFalse);
      expect(tester.takeException(), isNull);
    });

    iosTest('right to left mirrors', (tester) async {
      await useView(tester);
      final harness = _Harness(swipeBack: MorphSwipeBack.slide, textDirection: TextDirection.rtl);
      await tester.pumpWidget(harness.app);
      final home = sourceRect(tester);
      await open(tester);

      final gesture = await drag(tester, 370, rtl: true);
      expectFullSize(detailRect(tester));
      expect(detailRect(tester).left, lessThan(-300));
      expect(sourceRect(tester).left, greaterThan(home.left + 50));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(harness.removed.single.key, _pageKey);
    });

    iosTest('slides with Reduce Motion', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openSlide(tester);

      final gesture = await drag(tester, 370);
      expectFullSize(detailRect(tester));
      expect(detailRect(tester).left, greaterThan(300));
      expect(find.byKey(_sourceKey), findsOneWidget);
      await gesture.up();
      await expectSlidesOut(tester);
    });

    iosTest('the screen below stays put while the page morphs open and closed', (tester) async {
      await useView(tester);
      final harness = _Harness(swipeBack: MorphSwipeBack.slide);
      await tester.pumpWidget(harness.app);
      final home = find.byType(Scaffold, skipOffstage: false);

      await tester.tap(find.byKey(_sourceKey));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.getRect(home), full);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_closeKey));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(tester.getRect(home), full);
      }
      await tester.pumpAndSettle();
    });
  });

  group('fades follow the card size', () {
    double pageOpacityAt(double c) => c <= 0.12 ? 0 : (c >= 0.32 ? 1 : (c - 0.12) / 0.2);
    double closedOpacityAt(double c) => c >= 0.12 ? 0 : 1 - c / 0.12;

    double? opacityAbove(WidgetTester tester, Key key) {
      final fades = find.ancestor(of: find.byKey(key), matching: find.byType(FadeTransition));
      return fades.evaluate().isEmpty ? null : tester.widget<FadeTransition>(fades.first).opacity.value;
    }

    ShapeDecoration? cardDecoration(WidgetTester tester) {
      final boxes = find.ancestor(of: find.byKey(_detailKey), matching: find.byType(DecoratedBox));
      return boxes.evaluate().isEmpty ? null : tester.widget<DecoratedBox>(boxes.first).decoration as ShapeDecoration;
    }

    double? radiusOf(WidgetTester tester) {
      final shape = cardDecoration(tester)?.shape;
      return shape is RoundedRectangleBorder ? shape.borderRadius.resolve(TextDirection.ltr).topLeft.x : null;
    }

    final sampled = <double>[];

    void checkFrame(WidgetTester tester) {
      final decoration = cardDecoration(tester);
      if (decoration == null || find.byKey(_detailKey).evaluate().isEmpty) return;
      final c =
          (tester.getRect(find.byKey(_detailKey)).width - _sourceSize.width) / (_viewSize.width - _sourceSize.width);
      sampled.add(c);
      expect(decoration.color!.a, 1.0, reason: 'card must be opaque at c=$c');
      final page = opacityAbove(tester, _detailKey);
      if (page != null) expect(page, closeTo(pageOpacityAt(c), 0.03), reason: 'page opacity at c=$c');
      final copyInCard = find
          .ancestor(of: find.byKey(_sourceKey), matching: find.byType(FittedBox))
          .evaluate()
          .isNotEmpty;
      final closed = copyInCard ? opacityAbove(tester, _sourceKey) : null;
      if (closed != null) expect(closed, closeTo(closedOpacityAt(c), 0.03), reason: 'closed copy opacity at c=$c');
      if (c >= 0.12) expect(closed ?? 0, 0.0, reason: 'closed copy is gone at c=$c');
      final radius = radiusOf(tester);
      if (radius != null && c < 0.15) expect(radius, lessThanOrEqualTo(_sourceSize.width / 2 * (1 + c)));
    }

    setUp(sampled.clear);

    testWidgets('opening and closing', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);

      await tester.tap(find.byKey(_sourceKey));
      final radii = <double>[];
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        checkFrame(tester);
        final radius = radiusOf(tester);
        if (radius != null) radii.add(radius);
      }
      expect(sampled.length, greaterThan(10));
      expect(radii.first, lessThanOrEqualTo(_sourceSize.height / 2));
      for (var i = 1; i < radii.length; i++) {
        expect(radii[i], lessThanOrEqualTo(radii[i - 1] + 0.01), reason: 'corner radius shrinks steadily');
      }
      await tester.pumpAndSettle();

      sampled.clear();
      await tester.tap(find.byKey(_closeKey));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        checkFrame(tester);
      }
      expect(sampled.length, greaterThan(10));
      expect(sampled.any((c) => c < 0.15), isTrue);
      await tester.pumpAndSettle();
    });

    iosTest('dragging and releasing', (tester) async {
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await tester.startGesture(const Offset(4, 300));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      for (var i = 0; i < 18; i++) {
        await gesture.moveBy(const Offset(40, 0));
        await tester.pump();
        checkFrame(tester);
      }
      await gesture.up();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        checkFrame(tester);
      }
      expect(sampled.length, greaterThan(10));
      expect(sampled.any((c) => c < 0.15), isTrue);
      await tester.pumpAndSettle();
    });
  });

  group('Reduce Motion', () {
    void reduceMotion(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }

    double detailOpacity(WidgetTester tester) {
      final fades = find.ancestor(of: find.byKey(_detailKey), matching: find.byType(FadeTransition));
      return tester.widget<FadeTransition>(fades.first).opacity.value;
    }

    testWidgets('push and pop cross-fade at full screen with no moving card', (tester) async {
      reduceMotion(tester);
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);

      await tester.tap(find.byKey(_sourceKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(find.byKey(_detailKey)), Offset.zero & _viewSize);
      expect(detailOpacity(tester), allOf(greaterThan(0), lessThan(1)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_closeKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(find.byKey(_detailKey)), Offset.zero & _viewSize);
      expect(detailOpacity(tester), allOf(greaterThan(0), lessThan(1)));
      await tester.pumpAndSettle();
      expect(find.byKey(_detailKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    iosTest('edge swipe past half still pops', (tester) async {
      reduceMotion(tester);
      await useView(tester);
      final harness = _Harness();
      await tester.pumpWidget(harness.app);
      await open(tester);

      final gesture = await tester.startGesture(const Offset(4, 300));
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(370, 0));
      await tester.pump();
      expect(tester.getRect(find.byKey(_detailKey)), Offset.zero & _viewSize);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byKey(_detailKey), findsNothing);
      expect(harness.removed.single.key, _pageKey);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('source in a nested navigator, page on the root navigator: opens from the source rect', (tester) async {
    await useView(tester);
    final harness = _Harness(nested: true);
    await tester.pumpWidget(harness.app);
    final home = sourceRect(tester);
    expect(home.top, greaterThan(120));

    await tester.tap(find.byKey(_sourceKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    _expectRect(sourceRect(tester), home, tolerance: 12, skipHeight: true);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_closeKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 336));
    final last = tester.getRect(find.byKey(_sourceKey));
    await tester.pumpAndSettle();
    _expectRect(last, home, tolerance: 2, skipHeight: true);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page added without a transition, then popped: no exception', (tester) async {
    await useView(tester);
    final harness = _Harness(transitionDelegate: const _AddWithoutTransition());
    await tester.pumpWidget(harness.app);

    harness.pageOpen.value = true;
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_detailKey), findsOneWidget);
    expect(sourceVisible(tester), isFalse);

    await tester.tap(find.byKey(_closeKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 336));
    final last = tester.getRect(find.byKey(_sourceKey));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    _expectRect(last, tester.getRect(find.byKey(_sourceKey)), tolerance: 2, skipHeight: true);
    expect(sourceVisible(tester), isTrue);
  });
}

class _Stateful extends StatefulWidget {
  const _Stateful({required this.label});

  final String label;

  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState extends State<_Stateful> {
  int counter = 0;

  @override
  Widget build(BuildContext context) => Center(child: Text(widget.label));
}

class _AddWithoutTransition extends TransitionDelegate<dynamic> {
  const _AddWithoutTransition();

  @override
  Iterable<RouteTransitionRecord> resolve({
    required List<RouteTransitionRecord> newPageRouteHistory,
    required Map<RouteTransitionRecord?, RouteTransitionRecord> locationToExitingPageRoute,
    required Map<RouteTransitionRecord?, List<RouteTransitionRecord>> pageRouteToPagelessRoutes,
  }) {
    final results = <RouteTransitionRecord>[];
    for (final record in newPageRouteHistory) {
      if (record.isWaitingForEnteringDecision) record.markForAdd();
      results.add(record);
    }
    for (final record in locationToExitingPageRoute.values) {
      if (record.isWaitingForExitingDecision) record.markForComplete();
      results.add(record);
    }
    return results;
  }
}
