import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

const _tile = Key('tile');
const _page = Key('page');
const _closed = Color(0xFF000000);
const _middle = Color(0xFFFF0000);
const _open = Color(0xFFFFFFFF);
const _ms = 400;

Widget _app({
  ContainerTransitionType type = ContainerTransitionType.fade,
  ShapeBorder closedShape = const RoundedRectangleBorder(),
  ShapeBorder openShape = const RoundedRectangleBorder(),
}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: OpenContainer<void>(
        transitionDuration: const Duration(milliseconds: _ms),
        transitionType: type,
        closedColor: _closed,
        middleColor: _middle,
        openColor: _open,
        closedShape: closedShape,
        openShape: openShape,
        closedBuilder: (context, _) => const SizedBox(
          key: _tile,
          width: 100,
          height: 50,
          child: ColoredBox(color: Colors.blue),
        ),
        openBuilder: (context, _) => const SizedBox.expand(key: _page),
      ),
    ),
  ),
);

final Finder _card = find.byWidgetPredicate(
  (w) => w is Container && w.decoration is ShapeDecoration && w.child is Stack,
);

ShapeDecoration _decoration(WidgetTester tester) => tester.widget<Container>(_card).decoration! as ShapeDecoration;

double _opacity(WidgetTester tester, Key key) => tester
    .widget<FadeTransition>(find.ancestor(of: find.byKey(key), matching: find.byType(FadeTransition)).first)
    .opacity
    .value;

({double tile, double page, Color color}) _sample(WidgetTester tester) =>
    (tile: _opacity(tester, _tile), page: _opacity(tester, _page), color: _decoration(tester).color!);

double _ramp(double x, double from, double to) => ((x - from) / (to - from)).clamp(0.0, 1.0);

void _expectColor(Color actual, Color expected) {
  expect(actual.r, closeTo(expected.r, 0.02), reason: '$actual vs $expected');
  expect(actual.g, closeTo(expected.g, 0.02), reason: '$actual vs $expected');
  expect(actual.b, closeTo(expected.b, 0.02), reason: '$actual vs $expected');
}

Color _through(double x, Color a, Color b, double from1, double to1, Color c, double from2, double to2) =>
    x < from2 ? Color.lerp(a, b, _ramp(x, from1, to1))! : Color.lerp(b, c, _ramp(x, from2, to2))!;

Future<void> _startOpen(WidgetTester tester) async {
  await tester.tap(find.byKey(_tile));
  await tester.pump();
}

NavigatorState _navigator(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator));

void main() {
  for (final ContainerTransitionType type in ContainerTransitionType.values) {
    final bool through = type == ContainerTransitionType.fadeThrough;

    testWidgets('opening sequence ($type)', (tester) async {
      await tester.pumpWidget(_app(type: type));
      await _startOpen(tester);
      var last = 0.0;
      for (final double t in <double>[0.1, 0.175, 0.3, 0.45, 0.55, 0.8]) {
        await tester.pump(Duration(microseconds: ((t - last) * _ms * 1000).round()));
        last = t;
        final s = _sample(tester);
        expect(s.tile, closeTo(1 - _ramp(t, 0, 0.2), 0.01), reason: 'tile at $t');
        expect(s.page, closeTo(through ? _ramp(t, 0.2, 0.5) : _ramp(t, 0.15, 0.4), 0.01), reason: 'page at $t');
        _expectColor(
          s.color,
          through
              ? _through(t, _closed, _middle, 0, 0.35, _open, 0.35, 0.6)
              : Color.lerp(_closed, _open, _ramp(t, 0.2, 0.4))!,
        );
      }
      await tester.pumpAndSettle();
    });

    testWidgets('closing sequence ($type)', (tester) async {
      await tester.pumpWidget(_app(type: type));
      await _startOpen(tester);
      await tester.pumpAndSettle();
      _navigator(tester).pop();
      await tester.pump();
      var last = 0.0;
      for (final double p in <double>[0.05, 0.2, 0.3, 0.4, 0.475, 0.8]) {
        await tester.pump(Duration(microseconds: ((p - last) * _ms * 1000).round()));
        last = p;
        final s = _sample(tester);
        expect(s.page, closeTo(1 - (through ? _ramp(p, 0, 0.3) : _ramp(p, 0.1, 0.35)), 0.01), reason: 'page at $p');
        expect(s.tile, closeTo(through ? _ramp(p, 0.25, 0.55) : _ramp(p, 0.3, 0.5), 0.01), reason: 'tile at $p');
        _expectColor(
          s.color,
          through
              ? _through(p, _open, _middle, 0.1, 0.3, _closed, 0.3, 0.5)
              : Color.lerp(_open, _closed, _ramp(p, 0.15, 0.45))!,
        );
      }
      await tester.pumpAndSettle();
    });

    testWidgets('reversing mid-flight does not jump ($type)', (tester) async {
      const frame = Duration(milliseconds: 16);
      // The largest change one normal frame makes: 16/400 of the shortest
      // (0.2 long) ramp, and twice the colour's share for fadeThrough.
      const double step = 0.2 + 0.001;
      for (final int ms in <int>[40, 72, 120, 180, 260]) {
        await tester.pumpWidget(_app(type: type));
        await _startOpen(tester);
        await tester.pump(Duration(milliseconds: ms));
        var before = _sample(tester);
        _navigator(tester).pop();
        await tester.pump();
        for (var i = 0; i < 30; i++) {
          if (_card.evaluate().isEmpty) break;
          final after = _sample(tester);
          expect((after.tile - before.tile).abs(), lessThan(step), reason: 'tile, popped at $ms ms, frame $i');
          expect((after.page - before.page).abs(), lessThan(step), reason: 'page, popped at $ms ms, frame $i');
          for (final double delta in <double>[
            after.color.r - before.color.r,
            after.color.g - before.color.g,
            after.color.b - before.color.b,
          ]) {
            expect(delta.abs(), lessThan(step), reason: 'colour, popped at $ms ms, frame $i');
          }
          before = after;
          await tester.pump(frame);
        }
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a gesture starts and releases without a jump ($type)', (tester) async {
      await tester.pumpWidget(_app(type: type));
      await _startOpen(tester);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(4, 300));
      await gesture.moveBy(const Offset(21, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump();
      var s = _sample(tester);
      expect(s.tile, 0);
      expect(s.page, 1);
      _expectColor(s.color, _open);

      // Far enough that the size-driven fades are mid-way.
      await gesture.moveBy(const Offset(620, 0));
      await tester.pump();
      s = _sample(tester);
      expect(s.page, inExclusiveRange(0, 1));
      await gesture.up();
      await tester.pump();
      final released = _sample(tester);
      expect(released.tile, closeTo(s.tile, 0.01));
      expect(released.page, closeTo(s.page, 0.01));
      _expectColor(released.color, s.color);
      await tester.pumpAndSettle();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('size-driven fades never show both sides', (tester) async {
    await tester.pumpWidget(_app());
    await _startOpen(tester);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(4, 300));
    await gesture.moveBy(const Offset(21, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(1, 0));
    await tester.pump();
    for (var i = 0; i < 39; i++) {
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();
      final s = _sample(tester);
      final double size = OpenContainer.activeProgress.value;
      expect(s.tile, closeTo(1 - _ramp(size, 0, 0.12), 0.01), reason: 'tile at $size');
      expect(s.page, closeTo(_ramp(size, 0.12, 0.32), 0.01), reason: 'page at $size');
      expect(s.tile == 0 || s.page == 0, isTrue);
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  const light = Color(0xFFDDDDDD);
  const outlined = RoundedRectangleBorder(side: BorderSide(color: light, width: 2));
  const plain = RoundedRectangleBorder();
  for (final (String name, ShapeBorder closed, ShapeBorder open) in <(String, ShapeBorder, ShapeBorder)>[
    ('closed', outlined, plain),
    ('open', plain, outlined),
  ]) {
    testWidgets('an outline on the $name end only fades, keeping its colour', (tester) async {
      await tester.pumpWidget(_app(closedShape: closed, openShape: open));
      BorderSide side() => (_decoration(tester).shape as RoundedRectangleBorder).side;
      await _startOpen(tester);
      expect(side(), (closed as OutlinedBorder).side);

      await tester.pump(const Duration(milliseconds: 200));
      expect(side().color.r, closeTo(light.r, 0.001));
      expect(side().color.a, inExclusiveRange(0, 1));
      expect(side().width, inExclusiveRange(0, 2));

      await tester.pump(const Duration(milliseconds: 199));
      expect(side().width, name == 'open' ? closeTo(2, 0.05) : closeTo(0, 0.05));
      await tester.pumpAndSettle();
    });
  }
}
