import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

/// A focusable child that keeps State, so a remount shows as a new instance.
class _Probe extends StatefulWidget {
  const _Probe({required this.focusNode});

  final FocusNode focusNode;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      child: const SizedBox(width: 40, height: 20),
    );
  }
}

/// The decorations the div paints behind its content.
List<BoxDecoration?> _backgrounds(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(WDiv),
          matching: find.byType(DecoratedBox),
        ),
      )
      .where(
        (DecoratedBox box) => box.position == DecorationPosition.background,
      )
      .map((DecoratedBox box) => box.decoration as BoxDecoration?)
      .toList();
}

/// The decorations the div paints over its content (the ring).
List<BoxDecoration?> _foregrounds(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(WDiv),
          matching: find.byType(DecoratedBox),
        ),
      )
      .where(
        (DecoratedBox box) => box.position == DecorationPosition.foreground,
      )
      .map((DecoratedBox box) => box.decoration as BoxDecoration?)
      .toList();
}

/// The probe's offset inside the div, which a padding or margin moves.
Offset _inset(WidgetTester tester) {
  return tester.getTopLeft(find.byType(_Probe)) -
      tester.getTopLeft(find.byType(WDiv));
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  group('WDiv state shape', () {
    Future<(FocusNode, _ProbeState)> pumpProbe(
      WidgetTester tester,
      String className,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        wrapWithTheme(
          WDiv(
            className: className,
            child: _Probe(focusNode: node),
          ),
        ),
      );

      return (node, tester.state<_ProbeState>(find.byType(_Probe)));
    }

    Future<void> expectFocusKeepsChild(
      WidgetTester tester,
      String className, {
      required void Function(bool focused) paints,
    }) async {
      final (FocusNode node, _ProbeState before) = await pumpProbe(
        tester,
        className,
      );
      final Size idle = tester.getSize(find.byType(WDiv));
      expect(idle, const Size(40, 20));
      paints(false);

      node.requestFocus();
      await tester.pump();

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(node.hasPrimaryFocus, isTrue);
      paints(true);

      // The focus change is dispatched in a microtask, after the first frame.
      node.unfocus();
      await tester.pumpAndSettle();

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      // The held wrappers are no-ops: the idle box lays out as before focus.
      expect(tester.getSize(find.byType(WDiv)), idle);
      expect(tester.getSize(find.byType(_Probe)), const Size(40, 20));
      paints(false);
    }

    testWidgets('keeps a focused child mounted under focus:ring-2', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:ring-2 focus:ring-blue-500',
        paints: (bool focused) {
          final bool ringed = _foregrounds(tester)
              .any((BoxDecoration? ring) => ring?.border != null);
          expect(ringed, focused);
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:bg-*', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:bg-blue-500',
        paints: (bool focused) {
          final bool filled = _backgrounds(tester)
              .any((BoxDecoration? box) => box?.color != null);
          expect(filled, focused);
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:border-*', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:border-2 focus:border-blue-500',
        paints: (bool focused) {
          final bool stroked = _backgrounds(tester)
              .any((BoxDecoration? box) => box?.border != null);
          expect(stroked, focused);
          expect(_inset(tester), focused ? const Offset(2, 2) : Offset.zero);
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:p-*', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:p-4',
        paints: (bool focused) {
          expect(_inset(tester), focused ? const Offset(16, 16) : Offset.zero);
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:m-*', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:m-2',
        paints: (bool focused) {
          expect(_inset(tester), focused ? const Offset(8, 8) : Offset.zero);
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:opacity-*', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:opacity-50',
        paints: (bool focused) {
          final Iterable<Opacity> layers = tester.widgetList<Opacity>(
            find.descendant(
              of: find.byType(WDiv),
              matching: find.byType(Opacity),
            ),
          );
          expect(
            layers.map((Opacity layer) => layer.opacity),
            focused ? [0.5] : [1.0],
          );
        },
      );
    });

    testWidgets('keeps a focused child mounted under focus:text-*', (
      tester,
    ) async {
      Color? unfocused;
      await expectFocusKeepsChild(
        tester,
        'focus:text-[#ff0000]',
        paints: (bool focused) {
          final Color? color = DefaultTextStyle.of(
            tester.element(find.byType(_Probe)),
          ).style.color;
          unfocused ??= color;
          expect(color, focused ? const Color(0xFFFF0000) : unfocused);
        },
      );
      expect(unfocused, isNot(const Color(0xFFFF0000)));
    });

    testWidgets('keeps a focused child mounted while hover:bg-* flips', (
      tester,
    ) async {
      final (FocusNode node, _ProbeState before) = await pumpProbe(
        tester,
        'hover:bg-blue-500 p-2',
      );
      node.requestFocus();
      await tester.pump();
      expect(
        _backgrounds(tester).any((BoxDecoration? b) => b?.color != null),
        isFalse,
      );

      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: Offset.zero);
      await gesture.moveTo(tester.getCenter(find.byType(_Probe)));
      await tester.pump();

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(node.hasPrimaryFocus, isTrue);
      expect(
        _backgrounds(tester).any((BoxDecoration? b) => b?.color != null),
        isTrue,
      );

      await gesture.moveTo(const Offset(1, 1));
      await tester.pump();

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(node.hasPrimaryFocus, isTrue);
      expect(
        _backgrounds(tester).any((BoxDecoration? b) => b?.color != null),
        isFalse,
      );
    });

    testWidgets('keeps a selected: child mounted when states flip', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<String> states) {
        return wrapWithTheme(
          WDiv(
            className: 'selected:bg-blue-500 selected:ring-2',
            states: states,
            child: _Probe(focusNode: node),
          ),
        );
      }

      await tester.pumpWidget(build(const {}));
      final _ProbeState before = tester.state<_ProbeState>(find.byType(_Probe));
      node.requestFocus();
      await tester.pump();

      await tester.pumpWidget(build(const {'selected'}));

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(node.hasPrimaryFocus, isTrue);
      expect(
        _backgrounds(tester).any((BoxDecoration? b) => b?.color != null),
        isTrue,
      );
    });

    testWidgets('elides the wrappers of a className with no state variant', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'p-4 dark:bg-slate-900 md:m-2',
            child: SizedBox(width: 10, height: 10),
          ),
        ),
      );

      Finder inside(Type type) =>
          find.descendant(of: find.byType(WDiv), matching: find.byType(type));
      expect(inside(DecoratedBox), findsNothing);
      expect(inside(Opacity), findsNothing);
      expect(inside(DefaultTextStyle), findsNothing);
      // The padding and the `md:` margin: a breakpoint is no state.
      expect(inside(Padding), findsNWidgets(2));
    });
  });

  group('WDiv state shape geometry', () {
    Future<Size> sizeIn(
      WidgetTester tester,
      String className,
      Set<String> states,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 300,
            height: 300,
            child: Align(
              alignment: Alignment.topLeft,
              child: WDiv(
                className: className,
                states: states,
                child: const SizedBox(width: 8, height: 8),
              ),
            ),
          ),
        ),
      );

      return tester.getSize(find.byType(WDiv));
    }

    // A box the idle state built without its decoration put the padding
    // outside the clip, scroll or fraction (56 by 56, 158 wide); the box is
    // now held, so the idle size is the size the state draws at.
    for (final (String className, Size size) in [
      ('overflow-hidden w-10 h-10 p-2 selected:bg-red-500', const Size(40, 40)),
      ('overflow-y-auto h-10 p-2 selected:bg-red-500', const Size(24, 40)),
      ('w-1/2 p-2 selected:bg-red-500', const Size(150, 24)),
    ]) {
      testWidgets('sizes an idle $className as its live state', (tester) async {
        expect(await sizeIn(tester, className, const {}), size);
        expect(await sizeIn(tester, className, const {'selected'}), size);
      });
    }

    testWidgets('tweens a transition out of the idle decoration', (
      tester,
    ) async {
      Widget build(Set<String> states) => wrapWithTheme(
        WDiv(
          className: 'duration-200 selected:bg-[#ff0000]',
          states: states,
          child: const SizedBox(width: 20, height: 20),
        ),
      );
      Color? fill() => _backgrounds(tester).single?.color;

      await tester.pumpWidget(build(const {}));
      expect(fill(), isNull);

      await tester.pumpWidget(build(const {'selected'}));
      await tester.pump(const Duration(milliseconds: 100));
      final Color? midway = fill();
      expect(midway, isNotNull);
      expect(midway!.a, inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(fill(), const Color(0xFFFF0000));
    });
  });

  group('WDiv state shape hit testing', () {
    /// Taps [at] (relative to the div's top-left) on a div laid over a
    /// tappable backdrop, and reports whether the backdrop received it.
    Future<bool> tapReachesBelow(
      WidgetTester tester,
      String className, {
      Offset at = const Offset(50, 50),
    }) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: WDiv(
                    className: className,
                    child: const SizedBox(width: 100, height: 100),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tapAt(tester.getTopLeft(find.byType(WDiv)) + at);
      await tester.pump();

      return taps == 1;
    }

    testWidgets('lets a tap through an idle selected:bg-* div', (tester) async {
      expect(await tapReachesBelow(tester, 'selected:bg-red-500'), isTrue);
    });

    testWidgets('lets a tap through an idle selected:ring-2 div', (
      tester,
    ) async {
      expect(
        await tapReachesBelow(tester, 'selected:ring-2 selected:ring-red-500'),
        isTrue,
      );
    });

    testWidgets('lets a corner tap through an idle rounded ring div', (
      tester,
    ) async {
      expect(
        await tapReachesBelow(
          tester,
          'rounded-3xl bg-white selected:ring-2 selected:ring-red-500',
          at: const Offset(1, 1),
        ),
        isTrue,
      );
    });

    testWidgets('hit-tests a live decoration as before', (tester) async {
      expect(await tapReachesBelow(tester, 'bg-white'), isFalse);
      expect(
        await tapReachesBelow(
          tester,
          'rounded-3xl bg-white',
          at: const Offset(1, 1),
        ),
        isTrue,
      );
    });

    testWidgets('keeps the anchor hit area of focus: and hover: divs', (
      tester,
    ) async {
      // The `WAnchor` auto-wrap's opaque `MouseRegion` already took the tap on
      // master; the held wrappers change nothing there.
      expect(await tapReachesBelow(tester, 'focus:ring-2'), isFalse);
      expect(await tapReachesBelow(tester, 'hover:bg-red-500'), isFalse);
    });
  });
}
