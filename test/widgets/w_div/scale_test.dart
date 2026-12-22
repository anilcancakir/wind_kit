import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme
Widget wrapWithTheme(Widget child, {double focusScale = 1.0}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(focusScale: focusScale),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

/// A focusable child that keeps State, so a remount shows as a new instance.
class _Probe extends StatefulWidget {
  const _Probe({this.focusNode});

  final FocusNode? focusNode;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      child: const SizedBox(width: 100, height: 20),
    );
  }
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  /// The width the probe is painted at, every transform included.
  double paintedWidth(WidgetTester tester) =>
      tester.getRect(find.byType(_Probe)).width;

  Finder scales() => find.descendant(
    of: find.byType(WDiv),
    matching: find.byType(AnimatedScale),
  );

  Future<void> pumpDiv(
    WidgetTester tester,
    String className, {
    Set<String>? states,
    FocusNode? node,
    double focusScale = 1.0,
  }) {
    return tester.pumpWidget(
      wrapWithTheme(
        focusScale: focusScale,
        WDiv(
          className: className,
          states: states,
          child: _Probe(focusNode: node),
        ),
      ),
    );
  }

  group('WDiv scale', () {
    testWidgets('paints a preset and keeps the layout size', (tester) async {
      await pumpDiv(tester, 'w-40 h-12 bg-red-500 scale-50');

      expect(paintedWidth(tester), closeTo(80, 0.001));
      expect(tester.getSize(find.byType(WDiv)), const Size(160, 48));
    });

    testWidgets('paints an arbitrary value', (tester) async {
      await pumpDiv(tester, 'scale-[0.97]');

      expect(paintedWidth(tester), closeTo(97, 0.001));
      expect(tester.getSize(find.byType(WDiv)), const Size(100, 20));
    });

    testWidgets('keeps the margin outside the scaled box', (tester) async {
      await pumpDiv(tester, 'm-4 scale-50');

      expect(tester.getSize(find.byType(WDiv)), const Size(132, 52));
      expect(paintedWidth(tester), closeTo(50, 0.001));
    });

    testWidgets('a base scale keeps the child State across a breakpoint', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(500, 800);
      await pumpDiv(tester, 'scale-100 md:scale-50');
      final State before = tester.state(find.byType(_Probe));

      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpAndSettle();

      expect(paintedWidth(tester), closeTo(50, 0.001));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('builds no scale without a scale class', (tester) async {
      await pumpDiv(tester, 'p-4 selected:bg-red-500 duration-100');

      expect(scales(), findsNothing);
    });

    testWidgets('snaps on a state without a duration', (tester) async {
      await pumpDiv(tester, 'active:scale-50');
      expect(paintedWidth(tester), 100);

      await pumpDiv(tester, 'active:scale-50', states: {'active'});

      expect(paintedWidth(tester), closeTo(50, 0.001));
    });

    testWidgets('animates on a state with a duration', (tester) async {
      const String className = 'w-40 h-12 active:scale-50 duration-100';
      await pumpDiv(tester, className);
      await pumpDiv(tester, className, states: {'active'});
      await tester.pump(const Duration(milliseconds: 50));

      expect(paintedWidth(tester), closeTo(120, 0.001));
      expect(tester.getSize(find.byType(WDiv)), const Size(160, 48));

      await tester.pump(const Duration(milliseconds: 50));
      expect(paintedWidth(tester), closeTo(80, 0.001));
    });

    testWidgets('a screen named active does not hide the state', (
      tester,
    ) async {
      Widget build(Set<String> states) => MaterialApp(
        home: WindTheme(
          data: WindThemeData(screens: const {'active': 100}),
          child: Center(
            child: WDiv(
              className: 'active:scale-50',
              states: states,
              child: const _Probe(),
            ),
          ),
        ),
      );
      await tester.pumpWidget(build(const {}));
      expect(paintedWidth(tester), 100);

      await tester.pumpWidget(build({'active'}));
      expect(paintedWidth(tester), closeTo(50, 0.001));
    });

    testWidgets('scales on a real hover', (tester) async {
      await pumpDiv(tester, 'hover:scale-110');
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(WDiv)));
      await tester.pumpAndSettle();

      expect(paintedWidth(tester), closeTo(110, 0.001));
    });

    for (final String className in [
      'active:scale-95',
      'active:scale-95 duration-100',
      'active:scale-95 active:duration-100',
      'scale-105 active:scale-95',
    ]) {
      testWidgets('keeps the child State and focus: $className', (
        tester,
      ) async {
        final FocusNode node = FocusNode();
        addTearDown(node.dispose);
        await pumpDiv(tester, className, node: node);
        final State before = tester.state(find.byType(_Probe));
        node.requestFocus();
        await tester.pump();

        await pumpDiv(tester, className, node: node, states: {'active'});
        await tester.pumpAndSettle();
        expect(paintedWidth(tester), closeTo(95, 0.001));
        expect(tester.state(find.byType(_Probe)), same(before));
        expect(node.hasPrimaryFocus, isTrue);

        await pumpDiv(tester, className, node: node);
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(_Probe)), same(before));
        expect(node.hasPrimaryFocus, isTrue);
      });
    }

    testWidgets('multiplies focusScale in one AnimatedScale', (tester) async {
      const String className = 'focus:bg-red-500 active:scale-50';
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await pumpDiv(tester, className, node: node, focusScale: 1.2);
      final State before = tester.state(find.byType(_Probe));
      expect(scales(), findsOneWidget);
      expect(paintedWidth(tester), 100);

      node.requestFocus();
      await tester.pumpAndSettle();
      expect(paintedWidth(tester), closeTo(120, 0.001));

      await pumpDiv(
        tester,
        className,
        node: node,
        focusScale: 1.2,
        states: {'active'},
      );
      expect(scales(), findsOneWidget);
      expect(paintedWidth(tester), closeTo(60, 0.001));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('a state that turns the ring inset keeps the child State', (
      tester,
    ) async {
      const String className = 'p-4 focus:ring-2 active:ring-inset';
      await pumpDiv(tester, className, focusScale: 1.2);
      final State before = tester.state(find.byType(_Probe));

      await pumpDiv(tester, className, focusScale: 1.2, states: {'active'});
      expect(paintedWidth(tester), 100);
      expect(tester.state(find.byType(_Probe)), same(before));

      await pumpDiv(tester, className, focusScale: 1.2);
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('a held anchor that turns the ring inset keeps the child', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          focusScale: 1.2,
          WAnchor(
            onTap: () {},
            child: const WDiv(
              className: 'p-4 bg-white focus:ring-2 active:ring-inset',
              child: _Probe(),
            ),
          ),
        ),
      );
      final State before = tester.state(find.byType(_Probe));

      final TestGesture press = await tester.startGesture(
        tester.getCenter(find.byType(_Probe)),
      );
      await tester.pump();
      expect(tester.state(find.byType(_Probe)), same(before));

      await press.up();
      await tester.pump();
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('holds the scale of a base style through a state', (
      tester,
    ) async {
      Widget build(Set<String> states) => wrapWithTheme(
        WDiv(
          className: 'active:bg-red-500',
          style: const WindStyle(scale: 0.5),
          states: states,
          child: const _Probe(),
        ),
      );
      await tester.pumpWidget(build(const {}));
      final State before = tester.state(find.byType(_Probe));
      expect(paintedWidth(tester), closeTo(50, 0.001));

      await tester.pumpWidget(build({'active'}));
      expect(paintedWidth(tester), closeTo(50, 0.001));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('lands a tap pressed and released on the edge pixel', (
      tester,
    ) async {
      int taps = 0;
      bool pressed = false;
      await tester.pumpWidget(
        wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => Listener(
              onPointerDown: (_) => setState(() => pressed = true),
              onPointerUp: (_) => setState(() => pressed = false),
              child: WAnchor(
                onTap: () => taps++,
                child: WDiv(
                  className: 'w-40 h-12 active:scale-50',
                  states: pressed ? {'active'} : const {},
                  child: const _Probe(),
                ),
              ),
            ),
          ),
        ),
      );
      final Offset edge =
          tester.getTopLeft(find.byType(WAnchor).first) +
          const Offset(0.5, 0.5);

      final TestGesture press = await tester.startGesture(edge);
      await tester.pump(const Duration(milliseconds: 50));
      expect(paintedWidth(tester), closeTo(80, 0.001));
      await press.up();
      await tester.pumpAndSettle();

      expect(taps, 1);
    });
  });
}
