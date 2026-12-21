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
}
