import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// An `absolute` child centred on a computed point: `translate-*`,
/// `keep-inside`, and the offset given by parameter (#489).
const Key mark = Key('mark');

/// A 200x100 `relative` box at the top left holding [child].
Widget scale(Widget child) =>
    WDiv(className: 'relative w-[200px] h-[100px]', children: [child]);

/// A 40x20 box under [classes], with the key [mark] on what is inside it.
WDiv label(String classes, {double? leftFraction, double? topFraction}) => WDiv(
  className: 'absolute $classes',
  leftFraction: leftFraction,
  topFraction: topFraction,
  child: const SizedBox(key: mark, width: 40, height: 20),
);

Future<void> pumpAt(
  WidgetTester tester,
  Widget child, {
  double screen = 900,
  TextDirection direction = TextDirection.ltr,
}) {
  tester.view.physicalSize = Size(screen, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    MaterialApp(
      builder: (context, app) =>
          Directionality(textDirection: direction, child: app!),
      home: WindTheme(
        data: WindThemeData(),
        child: Scaffold(
          body: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

Offset topLeft(WidgetTester tester) => tester.getTopLeft(find.byKey(mark));

class Probe extends StatefulWidget {
  const Probe({super.key});

  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 40, height: 20);
}

void main() {
  setUp(WindParser.clearCache);

  group('translate on an absolute child', () {
    for (final (String classes, double left, double top) in [
      ('left-[15%] -translate-x-1/2', 10, 0),
      ('left-[50%] top-[50%] -translate-x-1/2 -translate-y-1/2', 80, 40),
      ('left-[50%] -translate-x-full', 60, 0),
      ('left-[50%] translate-x-1/2', 120, 0),
      ('left-[50%] -translate-x-[25%]', 90, 0),
      ('left-[50%] -translate-x-1/2 translate-x-0', 100, 0),
      ('left-[50%] translate-y-full', 100, 20),
      ('left-[100px] -translate-x-1/2', 80, 0),
      ('right-0 translate-x-1/2', 180, 0),
      ('-translate-x-1/2', -20, 0),
    ]) {
      testWidgets('places "$classes"', (tester) async {
        await pumpAt(tester, scale(label(classes)));

        expect(topLeft(tester), Offset(left, top));
      });
    }

    testWidgets('keeps the child under a breakpoint that turns it on', (
      tester,
    ) async {
      final Widget build = scale(
        const WDiv(
          className: 'absolute left-[100px] md:-translate-x-1/2',
          child: Probe(),
        ),
      );

      await pumpAt(tester, build, screen: 400);
      final State before = tester.state(find.byType(Probe));
      expect(tester.getTopLeft(find.byType(Probe)).dx, 100);

      await pumpAt(tester, build);
      expect(tester.state(find.byType(Probe)), same(before));
      expect(tester.getTopLeft(find.byType(Probe)).dx, 80);
    });

    testWidgets('moves taps and semantics with the child', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      int taps = 0;
      try {
        await pumpAt(
          tester,
          scale(
            WDiv(
              className: 'absolute left-[50%] -translate-x-1/2',
              child: GestureDetector(
                onTap: () => taps++,
                child: const Text('now'),
              ),
            ),
          ),
        );

        final Rect drawn = tester.getRect(find.text('now'));
        expect(drawn.center.dx, 100);
        await tester.tapAt(drawn.centerLeft + const Offset(1, 0));
        expect(taps, 1);
        final SemanticsNode node = tester.getSemantics(find.text('now'));
        expect(node.rect.width, drawn.width);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('is followed by Scrollable.ensureVisible', (tester) async {
      final ScrollController controller = ScrollController();
      addTearDown(controller.dispose);
      await pumpAt(
        tester,
        SizedBox(
          width: 100,
          child: SingleChildScrollView(
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: WDiv(
              className: 'relative w-[1000px] h-10',
              children: [label('left-[50%] -translate-x-full')],
            ),
          ),
        ),
      );

      await Scrollable.ensureVisible(tester.element(find.byKey(mark)));
      await tester.pump();

      expect(controller.offset, 460);
    });
  });

  group('keep-inside', () {
    for (final (String classes, double left, double top) in [
      ('left-[5%] -translate-x-1/2 keep-inside', 0, 0),
      ('left-[95%] -translate-x-1/2 keep-inside', 160, 0),
      ('left-[50%] -translate-x-1/2 keep-inside', 80, 0),
      ('left-4 top-[100%] keep-inside', 16, 80),
    ]) {
      testWidgets('places "$classes"', (tester) async {
        await pumpAt(tester, scale(label(classes)));

        expect(topLeft(tester), Offset(left, top));
      });
    }

    testWidgets('wraps a long child at the width of the parent', (
      tester,
    ) async {
      await pumpAt(
        tester,
        scale(
          const WDiv(
            className: 'absolute left-[50%] -translate-x-1/2 keep-inside',
            child: WText(
              'one two three four five six seven eight nine ten',
              key: mark,
            ),
          ),
        ),
      );

      final Rect drawn = tester.getRect(find.byKey(mark));
      expect(drawn.left, greaterThanOrEqualTo(0));
      expect(drawn.right, lessThanOrEqualTo(200));
      expect(drawn.height, greaterThan(30));
    });

    testWidgets('pins a child wider than the parent to the start', (
      tester,
    ) async {
      final Widget build = scale(
        const WDiv(
          className: 'absolute left-[50%] keep-inside',
          child: SizedBox(
            child: OverflowBox(
              fit: OverflowBoxFit.deferToChild,
              maxWidth: 300,
              child: SizedBox(key: mark, width: 300, height: 20),
            ),
          ),
        ),
      );
      final Finder outer = find.ancestor(
        of: find.byKey(mark),
        matching: find.byType(OverflowBox),
      );

      await pumpAt(tester, build);
      expect(tester.getTopLeft(outer).dx, 0);

      await pumpAt(tester, build, direction: TextDirection.rtl);
      expect(tester.getTopRight(outer).dx, 200);
    });
  });

  group('offsets by parameter', () {
    testWidgets('places the child at a fraction of the parent', (tester) async {
      await pumpAt(
        tester,
        scale(
          label(
            '-translate-x-1/2 -translate-y-1/2',
            leftFraction: 0.25,
            topFraction: 0.5,
          ),
        ),
      );

      expect(topLeft(tester), const Offset(30, 40));
    });

    testWidgets('follows a value computed at run time', (tester) async {
      await pumpAt(tester, scale(label('-translate-x-1/2', leftFraction: 0.3)));
      await pumpAt(tester, scale(label('-translate-x-1/2', leftFraction: 0.7)));

      expect(topLeft(tester).dx, 120);
    });

    testWidgets('wins over the left class', (tester) async {
      await pumpAt(tester, scale(label('left-4', leftFraction: 0.5)));

      expect(topLeft(tester).dx, 100);
    });
  });
}
