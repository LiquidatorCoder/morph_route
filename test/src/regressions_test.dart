import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morph_route/morph_route.dart';

const _tile = Key('tile');
const _detail = Key('detail');

class _Handles {
  VoidCallback? open;
  CloseContainerActionCallback<String>? close;
  Route<dynamic>? route;
  final List<String?> closed = <String?>[];
}

Widget _container(_Handles h, {Color scrim = Colors.transparent, Widget? content, Widget? page}) {
  return OpenContainer<String>(
    transitionDuration: const Duration(milliseconds: 300),
    scrimColor: scrim,
    onClosed: h.closed.add,
    closedBuilder: (context, open) {
      h.open ??= open;
      return SizedBox(
        key: _tile,
        width: 100,
        height: 50,
        child: ColoredBox(color: Colors.blue, child: content),
      );
    },
    openBuilder: (context, close) {
      h.close = close;
      h.route = ModalRoute.of(context);
      return page ?? const Scaffold(key: _detail, body: SizedBox.expand());
    },
  );
}

Widget _app(Widget home, {TransitionBuilder? builder}) => MaterialApp(
  builder: builder,
  home: Scaffold(body: Center(child: home)),
);

NavigatorState _navigator(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

Visibility _sourceVisibility(WidgetTester tester, Type type) => tester.widget<Visibility>(
  find
      .descendant(
        of: find.byType(type, skipOffstage: false),
        matching: find.byType(Visibility, skipOffstage: false),
        skipOffstage: false,
      )
      .first,
);

void _expectTileShown(WidgetTester tester) {
  expect(find.byKey(_tile).hitTestable(), findsOneWidget);
  expect(_sourceVisibility(tester, OpenContainer<String>).visible, isTrue);
}

void main() {
  setUp(() => OpenContainer.activeProgress.value = 0);

  testWidgets('1: closing a covered container removes it, not the route on top', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h)));
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    _navigator(tester).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('top'))));
    await tester.pumpAndSettle();

    h.close!(returnValue: 'done');
    await tester.pumpAndSettle();

    expect(find.text('top'), findsOneWidget);
    expect(h.closed, <String?>['done']);
    _navigator(tester).pop();
    await tester.pumpAndSettle();
    _expectTileShown(tester);
  });

  testWidgets('1: closing a closed container does nothing, also once disposed', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(const Text('root')));
    _navigator(tester).push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: _container(h))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();

    h.close!();
    await tester.pump(const Duration(milliseconds: 50));
    h.close!(); // while popping
    await tester.pumpAndSettle();
    h.close!(); // disposed
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(_tile), findsOneWidget);
    expect(h.closed, hasLength(1));
  });

  testWidgets('2: opening twice pushes one route, also during the close', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h)));
    h.open!();
    h.open!();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(_detail), findsOneWidget);

    h.close!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    h.open!();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(_detail), findsNothing);
    _expectTileShown(tester);

    h.open!();
    await tester.pumpAndSettle();
    expect(find.byKey(_detail), findsOneWidget);
  });

  testWidgets('3: closing a nested morph keeps the outer progress', (tester) async {
    final outer = _Handles();
    final inner = _Handles();
    await tester.pumpWidget(
      _app(
        _container(
          outer,
          page: Scaffold(
            body: Center(
              child: OpenContainer<void>(
                closedBuilder: (context, open) => const SizedBox(width: 80, height: 40, child: Text('inner')),
                openBuilder: (context, close) {
                  inner.route = ModalRoute.of(context);
                  return const Scaffold(body: Text('inner page'));
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('inner'));
    await tester.pumpAndSettle();

    _navigator(tester).pop();
    await tester.pumpAndSettle();

    expect(find.text('inner page'), findsNothing);
    expect(OpenContainer.activeProgress.value, 1);
  });

  Widget recedeAboveNavigator(BuildContext context, Widget? child) => MorphRecede(child: child!);

  testWidgets('4: a route removed under a MorphRecede above the Navigator does not throw', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h), builder: recedeAboveNavigator));
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();

    _navigator(tester).removeRoute(h.route!);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(OpenContainer.activeProgress.value, 0);
  });

  testWidgets('4: tearing the app down with a route open does not throw', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h), builder: recedeAboveNavigator));
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('4: a MorphPage added without a transition does not throw', (tester) async {
    final open = ValueNotifier<bool>(false);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: recedeAboveNavigator,
        home: ValueListenableBuilder<bool>(
          valueListenable: open,
          builder: (context, value, _) => Navigator(
            transitionDelegate: const _AddWithoutTransition(),
            pages: <Page<dynamic>>[
              const MaterialPage<void>(
                key: ValueKey('home'),
                child: Scaffold(
                  body: Center(
                    child: MorphSource(tag: 'a', child: SizedBox(width: 100, height: 50)),
                  ),
                ),
              ),
              if (value) const MorphPage<void>(key: ValueKey('page'), tag: 'a', child: Scaffold()),
            ],
            onDidRemovePage: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    open.value = true;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(OpenContainer.activeProgress.value, 1);
    open.value = false;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(OpenContainer.activeProgress.value, 0);
  });

  testWidgets('5: the closed copy in flight keeps the themes around the tile', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(
      _app(
        DefaultTextStyle(
          style: const TextStyle(fontSize: 31),
          child: Theme(
            data: ThemeData(splashColor: const Color(0xFF010203)),
            child: IconTheme(
              data: const IconThemeData(size: 37),
              child: _container(
                h,
                content: Builder(
                  builder: (context) => Text(
                    '${DefaultTextStyle.of(context).style.fontSize} ${IconTheme.of(context).size} '
                    '${Theme.of(context).splashColor == const Color(0xFF010203)}',
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_tile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    expect(
      tester.widget<Text>(find.descendant(of: find.byKey(_tile), matching: find.byType(Text))).data,
      '31.0 37.0 true',
    );
    await tester.pumpAndSettle();
  });

  testWidgets('6: a route removed mid-open gives the tile back', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h)));
    await tester.tap(find.byKey(_tile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    _navigator(tester).removeRoute(h.route!);
    await tester.pumpAndSettle();

    _expectTileShown(tester);
  });

  testWidgets('7: push and pop before the first build does not crash', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h)));
    h.open!();
    _navigator(tester).pop();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    _expectTileShown(tester);
  });

  testWidgets('8: the scrim fades in its own colour', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h, scrim: const Color(0x80FF0000))));
    await tester.tap(find.byKey(_tile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final Color scrim = tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .map((box) => box.color)
        .singleWhere((color) => color.r > 0 && color.g == 0 && color.a < 1);
    expect(scrim.r, closeTo(1, 0.001));
    await tester.pumpAndSettle();
  });

  testWidgets('9: closing to an unpainted kept-alive tile keeps the last good rect', (tester) async {
    final h = _Handles();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            children: <Widget>[
              _KeepAlive(
                child: Align(alignment: Alignment.topLeft, child: _container(h)),
              ),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    final Rect home = tester.getRect(find.byKey(_tile));
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    scroll.jumpTo(2000);
    await tester.pump();

    h.close!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 298));

    final Rect last = tester.getRect(find.byKey(_tile));
    expect(last.width, closeTo(home.width, 8));
    expect(last.topLeft.dx, closeTo(home.left, 8));
    expect(last.topLeft.dy, closeTo(home.top, 8));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final String where in <String>['in a hidden IndexedStack branch', 'off screen']) {
    testWidgets('10: a source $where is not used', (tester) async {
      final open = ValueNotifier<bool>(false);
      addTearDown(open.dispose);
      const source = MorphSource(tag: 'a', child: SizedBox(width: 100, height: 50));
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: open,
            builder: (context, value, _) => Navigator(
              pages: <Page<dynamic>>[
                MaterialPage<void>(
                  key: const ValueKey('home'),
                  child: Scaffold(
                    body: where == 'off screen'
                        ? const Stack(children: <Widget>[Positioned(left: -500, top: 0, child: source)])
                        : const IndexedStack(children: <Widget>[Text('shown'), source]),
                  ),
                ),
                if (value) const MorphPage<void>(key: ValueKey('page'), tag: 'a', child: Scaffold()),
              ],
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      );
      open.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // A morph publishes progress; the platform transition does not.
      expect(OpenContainer.activeProgress.value, 0);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('11: onClosed and PopScope work on a morph route', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(
      _app(
        _container(
          h,
          page: const PopScope(canPop: false, child: Scaffold(key: _detail)),
        ),
      ),
    );
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    await _navigator(tester).maybePop();
    await tester.pumpAndSettle();
    expect(find.byKey(_detail), findsOneWidget);

    h.close!(returnValue: 'x');
    await tester.pumpAndSettle();
    expect(h.closed, <String?>['x']);
  });

  testWidgets('12: the page scopes a route and a tappable container is a button', (tester) async {
    final semantics = tester.ensureSemantics();
    final h = _Handles();
    await tester.pumpWidget(_app(_container(h, content: const Text('label'))));
    expect(tester.getSemantics(find.text('label')), isSemantics(isButton: true, hasTapAction: true));

    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    expect(
      find.ancestor(
        of: find.byKey(_detail),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.scopesRoute ?? false) && w.explicitChildNodes,
        ),
      ),
      findsWidgets,
    );
    semantics.dispose();
  });

  testWidgets('a second MorphPage with the same tag does not share the owned source', (tester) async {
    final count = ValueNotifier<int>(0);
    addTearDown(count.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: count,
          builder: (context, value, _) => Navigator(
            pages: <Page<dynamic>>[
              const MaterialPage<void>(
                key: ValueKey('home'),
                child: Scaffold(
                  body: Center(
                    child: MorphSource(
                      tag: 'a',
                      child: SizedBox(key: _tile, width: 100, height: 50),
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < value; i++) MorphPage<void>(key: ValueKey(i), tag: 'a', child: const Scaffold()),
            ],
            onDidRemovePage: (_) {},
          ),
        ),
      ),
    );
    // The second opens while the first is still in flight.
    for (final int pages in <int>[1, 2]) {
      count.value = pages;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    count.value = 0;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_sourceVisibility(tester, MorphSource).visible, isTrue);
  });

  testWidgets('openContainer that finds no Navigator can be called again', (tester) async {
    final key = GlobalKey<OpenContainerState<void>>();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: OpenContainer<void>(
          key: key,
          closedBuilder: (context, _) => const SizedBox(),
          openBuilder: (context, _) => const SizedBox(),
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await expectLater(key.currentState!.openContainer(), throwsFlutterError);
    }
  });

  testWidgets('MorphTile does not fire onTap for an ignored open', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _app(
        MorphTile<void>(
          onTap: () => taps++,
          closedBuilder: (context) => const SizedBox(key: _tile, width: 100, height: 50),
          openBuilder: (context, _) => const Scaffold(key: _detail),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    _navigator(tester).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(find.byKey(_detail), findsNothing);
  });

  for (final bool reduce in <bool>[false, true]) {
    testWidgets('the closed copy is wrapped once, not every frame (reduce motion: $reduce)', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(reduceMotion: reduce);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final h = _Handles();
      await tester.pumpWidget(_app(_container(h)));
      await tester.tap(find.byKey(_tile));
      await tester.pump();
      ExcludeFocus wrapper() =>
          tester.widget<ExcludeFocus>(find.ancestor(of: find.byKey(_tile), matching: find.byType(ExcludeFocus)).first);
      await tester.pump(const Duration(milliseconds: 50));
      final ExcludeFocus first = wrapper();
      await tester.pump(const Duration(milliseconds: 50));
      expect(wrapper(), same(first));
      await tester.pumpAndSettle();
    });
  }

  group('MorphRecede follows only related navigators', () {
    const body = Key('body');
    double widthOf(WidgetTester tester, Key key) => tester.getRect(find.byKey(key, skipOffstage: false)).width;
    Widget receding(Key key, Widget child) => MorphRecede(
      scaleFloor: 0.5,
      child: SizedBox.expand(
        key: key,
        child: Center(child: child),
      ),
    );
    Widget opener(String label, {bool root = false}) => OpenContainer<void>(
      useRootNavigator: root,
      closedBuilder: (context, _) => Text(label),
      openBuilder: (context, _) => const Scaffold(),
    );
    Widget navigator(Widget home) => Navigator(
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => Material(child: home)),
    );

    testWidgets('not another tab', (tester) async {
      const a = Key('a'), b = Key('b'), above = Key('above');
      await tester.pumpWidget(
        MaterialApp(
          home: IndexedStack(
            index: 1,
            children: <Widget>[
              receding(above, navigator(receding(a, const Text('tab a')))),
              navigator(receding(b, opener('open'))),
            ],
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(widthOf(tester, b), 400);
      expect(widthOf(tester, a), 800);
      expect(widthOf(tester, above), 800);
    });

    testWidgets('a nested navigator under it, and the root navigator over it', (tester) async {
      for (final bool root in <bool>[false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(root),
            home: receding(body, navigator(Center(child: opener('open', root: root)))),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(widthOf(tester, body), 400, reason: 'root: $root');
        await tester.pumpWidget(const SizedBox());
      }

      await tester.pumpWidget(MaterialApp(home: navigator(receding(body, opener('open', root: true)))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(widthOf(tester, body), 400, reason: 'inside a nested navigator');
    });
  });

  for (final (double offset, bool morphs) in <(double, bool)>[(120, false), (80, true)]) {
    testWidgets('a source scrolled ${morphs ? 'partly' : 'fully'} out of an inner viewport', (tester) async {
      final open = ValueNotifier<bool>(false);
      addTearDown(open.dispose);
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: open,
            builder: (context, value, _) => Navigator(
              pages: <Page<dynamic>>[
                MaterialPage<void>(
                  key: const ValueKey('home'),
                  child: Scaffold(
                    body: Center(
                      child: SizedBox(
                        height: 200,
                        child: ListView(
                          controller: scroll,
                          children: const <Widget>[
                            MorphSource(tag: 'a', child: SizedBox(height: 100)),
                            SizedBox(height: 1000),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (value) const MorphPage<void>(key: ValueKey('page'), tag: 'a', child: Scaffold()),
              ],
              onDidRemovePage: (_) {},
            ),
          ),
        ),
      );
      scroll.jumpTo(offset);
      await tester.pump();
      open.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(OpenContainer.activeProgress.value, morphs ? greaterThan(0) : 0);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('closeContainer closes a bottom sheet and the container, with the value', (tester) async {
    final h = _Handles();
    final scaffold = GlobalKey<ScaffoldState>();
    await tester.pumpWidget(
      _app(
        _container(
          h,
          page: Scaffold(
            key: scaffold,
            body: const SizedBox.expand(key: _detail),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(_tile));
    await tester.pumpAndSettle();
    scaffold.currentState!.showBottomSheet((_) => const SizedBox(height: 100, child: Text('sheet')));
    await tester.pumpAndSettle();

    h.close!(returnValue: 'x');
    await tester.pumpAndSettle();

    expect(find.text('sheet'), findsNothing);
    expect(find.byKey(_detail), findsNothing);
    expect(h.closed, <String?>['x']);
    _expectTileShown(tester);
  });

  testWidgets('an InkWell and a ListTile survive the flight', (tester) async {
    final h = _Handles();
    await tester.pumpWidget(
      _app(
        _container(
          h,
          content: Column(
            children: <Widget>[
              InkWell(onTap: () {}, child: const Text('ink')),
              const Expanded(
                child: ClipRect(child: ListTile(title: Text('list'))),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getTopLeft(find.byKey(_tile)) + const Offset(90, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });
}

class _AddWithoutTransition extends TransitionDelegate<void> {
  const _AddWithoutTransition();

  @override
  Iterable<RouteTransitionRecord> resolve({
    required List<RouteTransitionRecord> newPageRouteHistory,
    required Map<RouteTransitionRecord?, RouteTransitionRecord> locationToExitingPageRoute,
    required Map<RouteTransitionRecord?, List<RouteTransitionRecord>> pageRouteToPagelessRoutes,
  }) {
    final results = <RouteTransitionRecord>[];
    void handleExiting(RouteTransitionRecord? location) {
      final RouteTransitionRecord? exiting = locationToExitingPageRoute[location];
      if (exiting == null) return;
      if (exiting.isWaitingForExitingDecision) exiting.markForComplete();
      results.add(exiting);
      handleExiting(exiting);
    }

    handleExiting(null);
    for (final RouteTransitionRecord record in newPageRouteHistory) {
      if (record.isWaitingForEnteringDecision) record.markForAdd();
      results.add(record);
      handleExiting(record);
    }
    return results;
  }
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
