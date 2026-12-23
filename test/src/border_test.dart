import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

const _top = Key('top');
const _bottom = Key('bottom');
const _pageTop = Key('page-top');
const _pageBottom = Key('page-bottom');
const _ms = 300;

const _border = RoundedRectangleBorder(side: BorderSide(width: 3));
const _pageBorder = RoundedRectangleBorder(side: BorderSide(width: 5));

Widget _edges(Key top, Key bottom) => Column(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: <Widget>[
    SizedBox(key: top, height: 10),
    SizedBox(key: bottom, height: 10),
  ],
);

Widget _container() => MaterialApp(
  home: Scaffold(
    body: Center(
      child: OpenContainer<void>(
        transitionDuration: const Duration(milliseconds: _ms),
        curve: Curves.linear,
        closedShape: _border,
        openShape: _pageBorder,
        closedBuilder: (context, _) => SizedBox(width: 200, height: 100, child: _edges(_top, _bottom)),
        openBuilder: (context, _) => _edges(_pageTop, _pageBottom),
      ),
    ),
  ),
);

Widget _page(ValueNotifier<bool> open) => MaterialApp(
  home: ValueListenableBuilder<bool>(
    valueListenable: open,
    builder: (context, value, _) => Navigator(
      pages: <Page<dynamic>>[
        MaterialPage<void>(
          key: const ValueKey('home'),
          child: Scaffold(
            body: Center(
              child: MorphSource(
                tag: 'a',
                closedShape: _border,
                child: SizedBox(width: 200, height: 100, child: _edges(_top, _bottom)),
              ),
            ),
          ),
        ),
        if (value)
          MorphPage<void>(
            key: const ValueKey('page'),
            tag: 'a',
            openShape: _pageBorder,
            curve: Curves.linear,
            transitionDuration: const Duration(milliseconds: _ms),
            reverseTransitionDuration: const Duration(milliseconds: _ms),
            child: _edges(_pageTop, _pageBottom),
          ),
      ],
      onDidRemovePage: (_) {},
    ),
  ),
);

List<Rect> _rects(WidgetTester tester, List<Key> keys) => <Rect>[
  for (final Key key in keys) tester.getRect(find.byKey(key)),
];

void _expectSame(List<Rect> actual, List<Rect> expected, String when) {
  for (var i = 0; i < actual.length; i++) {
    for (final (double a, double b) in <(double, double)>[
      (actual[i].left, expected[i].left),
      (actual[i].top, expected[i].top),
      (actual[i].right, expected[i].right),
      (actual[i].bottom, expected[i].bottom),
    ]) {
      expect(a, closeTo(b, 0.1), reason: '$when: ${actual[i]} vs ${expected[i]}');
    }
  }
}

const _nearlyDone = Duration(microseconds: _ms * 1000 - 10);

void main() {
  const closedKeys = <Key>[_top, _bottom];
  const pageKeys = <Key>[_pageTop, _pageBottom];

  for (final bool reduce in <bool>[false, true]) {
    for (final bool paged in <bool>[false, true]) {
      final name = '${paged ? 'MorphPage' : 'OpenContainer'}, reduce motion: $reduce';

      testWidgets('bordered shapes do not snap at either end ($name)', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(reduceMotion: reduce);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        final open = ValueNotifier<bool>(false);
        addTearDown(open.dispose);
        await tester.pumpWidget(paged ? _page(open) : _container());
        final List<Rect> rest = _rects(tester, closedKeys);

        if (paged) {
          open.value = true;
        } else {
          await tester.tapAt(const Offset(400, 300));
        }
        await tester.pump();
        _expectSame(_rects(tester, closedKeys), rest, 'first opening frame');

        await tester.pump(_nearlyDone);
        // Reduce Motion lays the page out full size from the start.
        final List<Rect> arriving = _rects(tester, pageKeys);
        await tester.pumpAndSettle();
        _expectSame(arriving, _rects(tester, pageKeys), 'end of the opening');

        if (paged) {
          open.value = false;
        } else {
          tester.state<NavigatorState>(find.byType(Navigator)).pop();
        }
        await tester.pump();
        await tester.pump();
        await tester.pump(_nearlyDone);
        _expectSame(_rects(tester, closedKeys), rest, 'end of the close');
        await tester.pumpAndSettle();
        _expectSame(_rects(tester, closedKeys), rest, 'at rest again');
      });
    }
  }
}
