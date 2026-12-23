import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

const _tile = Key('tile');
const _detail = Key('detail');
const _homeChild = Key('home-child');
const _size = Size(800, 600);

Widget _morph({
  bool useTile = true,
  MorphSwipeBack swipeBack = MorphSwipeBack.morph,
  Curve curve = Curves.fastOutSlowIn,
  Curve? reverseCurve,
  double peakCornerRadius = 0,
  ContainerTransitionType type = ContainerTransitionType.fade,
  Color? overlay,
  VoidCallback? onTap,
  Widget page = const Scaffold(key: _detail, body: SizedBox.expand()),
}) {
  Widget content(BuildContext context) => const SizedBox(
    key: _tile,
    width: 100,
    height: 50,
    child: ColoredBox(color: Colors.blue),
  );
  const shape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  if (useTile) {
    return MorphTile<void>(
      swipeBack: swipeBack,
      curve: curve,
      reverseCurve: reverseCurve,
      peakCornerRadius: peakCornerRadius,
      transitionType: type,
      transitionDuration: const Duration(milliseconds: 400),
      closedShape: shape,
      pressedOverlayColor: overlay,
      onTap: onTap,
      closedBuilder: content,
      openBuilder: (context, _) => page,
    );
  }
  return OpenContainer<void>(
    swipeBack: swipeBack,
    curve: curve,
    reverseCurve: reverseCurve,
    peakCornerRadius: peakCornerRadius,
    transitionType: type,
    transitionDuration: const Duration(milliseconds: 400),
    closedShape: shape,
    closedBuilder: (context, _) => content(context),
    openBuilder: (context, _) => page,
  );
}

Widget _app(Widget morph, {TextDirection direction = TextDirection.ltr}) => MaterialApp(
  builder: (context, child) => Directionality(textDirection: direction, child: child!),
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: morph),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(_tile));
  await tester.pumpAndSettle();
}

double get _progress => OpenContainer.activeProgress.value;

// The morphing card: the decorated container holding both screens.
Container _card(WidgetTester tester) => tester.widget<Container>(
  find.byWidgetPredicate((w) => w is Container && w.decoration is ShapeDecoration && w.child is Stack),
);

double _cardRadius(WidgetTester tester) {
  final shape = (_card(tester).decoration! as ShapeDecoration).shape as RoundedRectangleBorder;
  return shape.borderRadius.resolve(TextDirection.ltr).topLeft.x;
}

Rect _cardRect(WidgetTester tester) => tester.getRect(
  find.byWidgetPredicate((w) => w is Container && w.decoration is ShapeDecoration && w.child is Stack),
);

Future<void> _back(WidgetTester tester, String method, {double progress = 0, bool button = false}) async {
  final bool hasEvent = method == 'startBackGesture' || method == 'updateBackGestureProgress';
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    SystemChannels.backGesture.codec.encodeMethodCall(
      MethodCall(
        method,
        hasEvent
            ? <String, Object?>{
                'touchOffset': button ? null : <double>[5, 300],
                'progress': progress,
                'swipeEdge': 0,
              }
            : null,
      ),
    ),
    (_) {},
  );
  await tester.pump();
}

void main() {
  setUp(() => OpenContainer.activeProgress.value = 0);

  testWidgets('nested morphs: progress is the max and each recede follows the routes above it', (tester) async {
    Widget scaled(Key key, Widget child) => MorphRecede(
      scaleFloor: 0.5,
      child: SizedBox.expand(
        key: key,
        child: Center(child: child),
      ),
    );
    double widthOf(Key key) => tester.getRect(find.byKey(key, skipOffstage: false)).width;
    const pageChild = Key('page-child');

    await tester.pumpWidget(
      MaterialApp(
        home: scaled(
          _homeChild,
          OpenContainer<void>(
            closedBuilder: (context, _) => const Text('outer'),
            openBuilder: (context, _) => Scaffold(
              body: scaled(
                pageChild,
                OpenContainer<void>(
                  closedBuilder: (context, _) => const Text('inner'),
                  openBuilder: (context, _) => const Scaffold(body: Text('inner page')),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('outer'));
    await tester.pumpAndSettle();
    expect(_progress, 1);
    expect(widthOf(pageChild), _size.width, reason: 'ignores the route it sits in');

    await tester.tap(find.text('inner'));
    await tester.pumpAndSettle();
    expect(widthOf(pageChild), _size.width / 2);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_progress, 1);
    expect(widthOf(pageChild), inExclusiveRange(_size.width / 2, _size.width));
    await tester.pumpAndSettle();
    expect(_progress, 1);
    expect(widthOf(pageChild), _size.width);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(_progress, 0);
    expect(widthOf(_homeChild), _size.width);
  });

  testWidgets('MorphRecede peakCornerRadius rounds as it recedes, not at rest', (tester) async {
    final progress = ValueNotifier<double>(0);
    addTearDown(progress.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MorphRecede(progress: progress, peakCornerRadius: 24, curve: Curves.linear, child: const SizedBox()),
      ),
    );
    ClipRRect clip() => tester.widget<ClipRRect>(find.byType(ClipRRect));
    expect(clip().clipBehavior, Clip.none);

    progress.value = 0.5;
    await tester.pump();
    expect(clip().clipBehavior, Clip.antiAlias);
    expect(clip().borderRadius, BorderRadius.circular(12));
  });

  for (final useTile in <bool>[true, false]) {
    final name = useTile ? 'MorphTile' : 'OpenContainer';

    group('$name edge swipe', () {
      Future<void> pumpOpen(
        WidgetTester tester, {
        MorphSwipeBack swipeBack = MorphSwipeBack.morph,
        TextDirection direction = TextDirection.ltr,
        Widget? page,
      }) async {
        await tester.pumpWidget(
          _app(
            _morph(
              useTile: useTile,
              swipeBack: swipeBack,
              page: page ?? const Scaffold(key: _detail, body: SizedBox.expand()),
            ),
            direction: direction,
          ),
        );
        await _open(tester);
      }

      Future<TestGesture> drag(WidgetTester tester, double dx, {bool rtl = false}) async {
        final sign = rtl ? -1.0 : 1.0;
        final gesture = await tester.startGesture(Offset(rtl ? _size.width - 4 : 4, 300));
        await gesture.moveBy(Offset(30 * sign, 0));
        await tester.pump();
        await gesture.moveBy(Offset(dx * sign, 0));
        await tester.pump();
        return gesture;
      }

      Future<void> expectGesture(WidgetTester tester, bool active) async {
        expect(tester.state<NavigatorState>(find.byType(Navigator)).userGestureInProgress, active);
      }

      for (final double distance in <double>[500, 100]) {
        final commits = distance > 400;
        testWidgets(commits ? 'commits past half' : 'cancels before half', (tester) async {
          await pumpOpen(tester);
          final gesture = await drag(tester, distance);
          expect(_progress, closeTo(1 - distance / _size.width, 0.06));
          expect(_cardRect(tester).width, lessThan(_size.width));
          await gesture.up();
          await tester.pumpAndSettle();

          expect(_progress, commits ? 0.0 : 1.0);
          expect(find.byKey(_detail), commits ? findsNothing : findsOneWidget);
          await expectGesture(tester, false);
        }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
      }

      testWidgets('a fling pops', (tester) async {
        await pumpOpen(tester);
        await tester.flingFrom(const Offset(4, 300), const Offset(150, 0), 2000);
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsNothing);
        expect(find.byKey(_tile).hitTestable(), findsOneWidget);
        expect(tester.getRect(find.byKey(_tile)), const Rect.fromLTWH(0, 0, 100, 50));
        expect(_progress, 0);
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

      testWidgets('mirrors right to left', (tester) async {
        await pumpOpen(tester, direction: TextDirection.rtl);
        final gesture = await drag(tester, 500, rtl: true);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsNothing);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('respects PopScope(canPop: false)', (tester) async {
        await pumpOpen(
          tester,
          page: const PopScope(canPop: false, child: Scaffold(key: _detail)),
        );
        final gesture = await drag(tester, 500);
        expect(_progress, 1);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('is off with MorphSwipeBack.none', (tester) async {
        await pumpOpen(tester, swipeBack: MorphSwipeBack.none);
        final gesture = await drag(tester, 500);
        expect(_progress, 1);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsOneWidget);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

      testWidgets('slide moves the whole page', (tester) async {
        await pumpOpen(tester, swipeBack: MorphSwipeBack.slide);
        final gesture = await drag(tester, 500);
        expect(tester.getRect(find.byKey(_detail)).size, _size);
        expect(tester.getRect(find.byKey(_detail)).left, greaterThan(400));
        expect(_progress, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsNothing);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    });
  }

  group('Android predictive back', () {
    Future<void> pumpOpen(WidgetTester tester, {MorphSwipeBack swipeBack = MorphSwipeBack.morph}) async {
      await tester.pumpWidget(_app(_morph(swipeBack: swipeBack)));
      await _open(tester);
    }

    bool userGesture(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator)).userGestureInProgress;

    for (final MorphSwipeBack swipeBack in <MorphSwipeBack>[MorphSwipeBack.morph, MorphSwipeBack.slide]) {
      testWidgets('previews part of the morph and commits ($swipeBack)', (tester) async {
        await pumpOpen(tester, swipeBack: swipeBack);
        await _back(tester, 'startBackGesture');
        expect(userGesture(tester), isTrue);
        await _back(tester, 'updateBackGestureProgress', progress: 1);
        expect(_progress, closeTo(0.65, 0.001));
        expect(_cardRect(tester).width, lessThan(_size.width));

        await _back(tester, 'commitBackGesture');
        await tester.pumpAndSettle();
        expect(find.byKey(_detail), findsNothing);
        expect(_progress, 0.0);
        expect(userGesture(tester), isFalse);
      });
    }

    testWidgets('cancel springs back to exactly 1, and can start again', (tester) async {
      await pumpOpen(tester);
      for (var i = 0; i < 2; i++) {
        await _back(tester, 'startBackGesture');
        await _back(tester, 'updateBackGestureProgress', progress: 0.8);
        await _back(tester, 'updateBackGestureProgress');
        await _back(tester, 'updateBackGestureProgress', progress: 0.8);
        expect(_progress, lessThan(1));
        await _back(tester, 'cancelBackGesture');
        await tester.pumpAndSettle();
        expect(_progress, 1.0);
        expect(find.byKey(_detail), findsOneWidget);
        expect(userGesture(tester), isFalse);
      }
    });

    testWidgets('ignores a button event, which still pops', (tester) async {
      await pumpOpen(tester);
      await _back(tester, 'startBackGesture', button: true);
      expect(userGesture(tester), isFalse);
      expect(_progress, 1);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
    });

    testWidgets('none leaves the pop to the system', (tester) async {
      await pumpOpen(tester, swipeBack: MorphSwipeBack.none);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 1);
      expect(_progress, 1);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_detail), findsNothing);
    });

    testWidgets('leaves a covered route alone', (tester) async {
      await pumpOpen(tester);
      // A route without its own predictive back handling.
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => const Scaffold(body: Text('top'))));
      await tester.pumpAndSettle();
      await _back(tester, 'startBackGesture');
      expect(userGesture(tester), isFalse);
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('top'), findsNothing);
      expect(find.byKey(_detail), findsOneWidget);
    });

    testWidgets('a route removed mid-gesture ends the user gesture', (tester) async {
      Route<dynamic>? route;
      await tester.pumpWidget(
        _app(
          OpenContainer<void>(
            closedBuilder: (context, _) => const SizedBox(key: _tile, width: 100, height: 50),
            openBuilder: (context, _) {
              route = ModalRoute.of(context);
              return const Scaffold(key: _detail);
            },
          ),
        ),
      );
      await _open(tester);
      await _back(tester, 'startBackGesture');
      await _back(tester, 'updateBackGestureProgress', progress: 0.5);
      tester.state<NavigatorState>(find.byType(Navigator)).removeRoute(route!);
      await tester.pumpAndSettle();
      await _back(tester, 'commitBackGesture');
      expect(userGesture(tester), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('motion', () {
    Future<void> startOpen(WidgetTester tester, {required int ms}) async {
      await tester.tap(find.byKey(_tile));
      await tester.pump();
      await tester.pump(Duration(milliseconds: ms));
    }

    testWidgets('curve shapes the opening and reverseCurve the closing', (tester) async {
      await tester.pumpWidget(_app(_morph(useTile: false, curve: Curves.linear, reverseCurve: const Threshold(0.9))));
      await startOpen(tester, ms: 100);
      expect(_cardRect(tester).width, closeTo(100 + 700 * 0.25, 0.5));
      await tester.pumpAndSettle();

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Animation at 0.75, under the threshold: already at the source.
      expect(_cardRect(tester).width, closeTo(100, 0.5));
      await tester.pumpAndSettle();
    });

    testWidgets('reverseCurve defaults to the flipped curve', (tester) async {
      await tester.pumpWidget(_app(_morph(useTile: false, curve: Curves.easeIn)));
      await _open(tester);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_cardRect(tester).width, closeTo(100 + 700 * Curves.easeIn.flipped.transform(0.75), 0.5));
      await tester.pumpAndSettle();
    });

    for (final ContainerTransitionType type in ContainerTransitionType.values) {
      testWidgets('an overshooting curve is safe ($type)', (tester) async {
        await tester.pumpWidget(_app(_morph(curve: Curves.easeInOutBack, type: type, swipeBack: MorphSwipeBack.morph)));
        await tester.tap(find.byKey(_tile));
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('peakCornerRadius rounds mid-flight and keeps both ends', (tester) async {
      await tester.pumpWidget(_app(_morph(curve: Curves.linear, peakCornerRadius: 40)));
      await startOpen(tester, ms: 0);
      expect(_cardRadius(tester), 8);
      await tester.pump(const Duration(milliseconds: 200));
      expect(_cardRadius(tester), closeTo(40, 1e-6));
      await tester.pump(const Duration(milliseconds: 199));
      expect(_cardRadius(tester), lessThan(1));
      await tester.pumpAndSettle();
    });

    testWidgets('a square open card is not clipped at rest', (tester) async {
      await tester.pumpWidget(_app(_morph()));
      await _open(tester);
      final Container full = tester.widget<Container>(
        find.ancestor(of: find.byKey(_detail), matching: find.byType(Container)).first,
      );
      expect(full.clipBehavior, Clip.none);
    });
  });

  group('MorphTile keyboard and pointer', () {
    const overlay = Color(0xFF336699);

    Color? tint(WidgetTester tester) {
      final container = tester.widget<Container>(
        find.descendant(of: find.byType(AnimatedContainer), matching: find.byType(Container)),
      );
      return (container.decoration as BoxDecoration?)?.color;
    }

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('${key.keyLabel.trim().isEmpty ? 'Space' : key.keyLabel} opens it', (tester) async {
        var taps = 0;
        await tester.pumpWidget(_app(_morph(overlay: overlay, onTap: () => taps++)));
        expect(tint(tester)!.a, 0);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(tint(tester)!.a, closeTo(0.5, 0.01));

        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(taps, 1);
        expect(find.byKey(_detail), findsOneWidget);

        // Focus comes back to the tile.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(taps, 2);
      });
    }

    testWidgets('a mouse over it shows a click cursor and half the tint', (tester) async {
      tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.automatic);
      await tester.pumpWidget(_app(_morph(overlay: overlay)));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 500));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byKey(_tile)));
      await tester.pumpAndSettle();

      expect(tint(tester)!.a, closeTo(0.5, 0.01));
      expect(RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    });
  });
}
