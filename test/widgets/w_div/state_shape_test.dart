import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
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

    testWidgets('keeps a focused child mounted under focus:p-[10%]', (
      tester,
    ) async {
      await expectFocusKeepsChild(
        tester,
        'focus:p-[10%]',
        paints: (bool focused) {
          // 10% of the 800 px wide containing block.
          expect(_inset(tester), focused ? const Offset(80, 80) : Offset.zero);
        },
      );
    });

    /// Pumps a div styled by custom [states] around the probe, then flips to
    /// [live], and returns the probe's State before and after the flip.
    Future<(_ProbeState, _ProbeState)> flipStates(
      WidgetTester tester,
      String className,
      Set<String> live,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<String> states) => wrapWithTheme(
        WDiv(
          className: className,
          states: states,
          child: _Probe(focusNode: node),
        ),
      );

      await tester.pumpWidget(build(const {}));
      final _ProbeState before = tester.state<_ProbeState>(find.byType(_Probe));
      await tester.pumpWidget(build(live));

      return (before, tester.state<_ProbeState>(find.byType(_Probe)));
    }

    bool ringed(WidgetTester tester) =>
        _foregrounds(tester).any((BoxDecoration? ring) => ring?.border != null);

    testWidgets('holds a stacked-state ring beside a state that hides', (
      tester,
    ) async {
      final (_ProbeState before, _ProbeState after) = await flipStates(
        tester,
        'gone:hidden selected:lit:ring-2 selected:lit:ring-red-500',
        const {'selected', 'lit'},
      );

      expect(after, same(before));
      expect(ringed(tester), isTrue);
    });

    testWidgets('holds a stacked-state ring beside a stacked hide', (
      tester,
    ) async {
      final (_ProbeState before, _ProbeState after) = await flipStates(
        tester,
        'selected:lit:hidden selected:dim:ring-2 selected:dim:ring-red-500',
        const {'selected', 'dim'},
      );

      expect(after, same(before));
      expect(ringed(tester), isTrue);
    });

    testWidgets('holds a stacked-state ring past the exhaustive state limit', (
      tester,
    ) async {
      // Seven states: pairs and the non-hiding all-on member replace the
      // full power set.
      final (_ProbeState before, _ProbeState after) = await flipStates(
        tester,
        'a:m-1 b:m-1 c:m-1 d:m-1 gone:hidden '
        'selected:lit:ring-2 selected:lit:ring-red-500',
        const {'selected', 'lit'},
      );

      expect(after, same(before));
      expect(ringed(tester), isTrue);
    });

    testWidgets('holds the animated box under a state-scoped duration', (
      tester,
    ) async {
      final (_ProbeState before, _ProbeState after) = await flipStates(
        tester,
        'bg-white selected:duration-300 selected:bg-[#ff0000]',
        const {'selected'},
      );

      expect(after, same(before));
    });

    testWidgets('animates into a state-scoped duration and lands out of it', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<String> states) => wrapWithTheme(
        WDiv(
          className: 'selected:duration-300 selected:opacity-50',
          states: states,
          child: _Probe(focusNode: node),
        ),
      );
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byType(WDiv),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;
      double painted() => tester
          .renderObject<RenderAnimatedOpacity>(
            find.descendant(
              of: find.byType(WDiv),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity
          .value;

      await tester.pumpWidget(build(const {}));
      final _ProbeState before = tester.state<_ProbeState>(find.byType(_Probe));
      expect(opacity(), 1.0);

      // Into the state: its duration applies, so the fade tweens.
      await tester.pumpWidget(build(const {'selected'}));
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(painted(), inExclusiveRange(0.5, 1.0));
      await tester.pumpAndSettle();
      expect(painted(), 0.5);

      // Out of it: no duration is live, so the opacity lands at once.
      await tester.pumpWidget(build(const {}));
      await tester.pump();
      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(painted(), 1.0);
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

    // With no content and no live box class there is nothing to draw, so the
    // held box stays empty instead of filling its parent.
    for (final (String className, Size live) in [
      ('selected:w-2 selected:h-2 selected:bg-blue-500', const Size(8, 8)),
      (
        'duration-200 selected:w-2 selected:h-2 selected:bg-blue-500',
        const Size(8, 8),
      ),
      ('selected:bg-blue-500', const Size(300, 300)),
      ('duration-200 selected:bg-blue-500', const Size(300, 300)),
      ('place-items-center selected:ring-2', const Size(300, 300)),
    ]) {
      testWidgets('sizes an idle childless $className at zero', (tester) async {
        Widget build(Set<String> states) => wrapWithTheme(
          SizedBox(
            width: 300,
            height: 300,
            child: Center(
              child: WDiv(className: className, states: states),
            ),
          ),
        );

        await tester.pumpWidget(build(const {}));
        expect(tester.getSize(find.byType(WDiv)), Size.zero);

        await tester.pumpWidget(build(const {'selected'}));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(WDiv)), live);

        await tester.pumpWidget(build(const {}));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(WDiv)), Size.zero);
      });
    }

    testWidgets('keeps the padding of an idle childless box', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(const WDiv(className: 'p-4 hover:bg-blue-500')),
      );

      expect(tester.getSize(find.byType(WDiv)), const Size(32, 32));
    });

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

  group('WDiv state shape resolution', () {
    Future<(_ProbeState, _ProbeState)> flipWith(
      WidgetTester tester,
      String className, {
      Set<String> live = const {'selected'},
      WindStyle? style,
      WindThemeData? theme,
    }) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      Widget build(Set<String> states) => MaterialApp(
        home: WindTheme(
          data: theme ?? WindThemeData(),
          child: Scaffold(
            body: Center(
              child: WDiv(
                className: className,
                style: style,
                states: states,
                child: _Probe(focusNode: node),
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(build(const {}));
      final _ProbeState before = tester.state<_ProbeState>(find.byType(_Probe));
      // Pumped through the whole animation both ways: a tween that cannot
      // interpolate throws mid-flight, not on the first frame.
      await tester.pumpWidget(build(live));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final _ProbeState after = tester.state<_ProbeState>(find.byType(_Probe));
      await tester.pumpWidget(build(const {}));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));

      return (before, after);
    }

    testWidgets('holds a base padding a state zeroes', (tester) async {
      final (_ProbeState before, _ProbeState after) = await flipWith(
        tester,
        'selected:p-0',
        style: const WindStyle(padding: EdgeInsets.all(8)),
      );

      expect(after, same(before));
      expect(_inset(tester), const Offset(8, 8));
    });

    testWidgets('holds a base margin a state zeroes', (tester) async {
      final (_ProbeState before, _ProbeState after) = await flipWith(
        tester,
        'selected:m-0',
        style: const WindStyle(margin: EdgeInsets.all(8)),
      );

      expect(after, same(before));
      expect(_inset(tester), const Offset(8, 8));
    });

    testWidgets('holds a base decoration a state recolours', (tester) async {
      final (_ProbeState before, _ProbeState after) = await flipWith(
        tester,
        'selected:bg-[#ff0000]',
        style: const WindStyle(
          decoration: BoxDecoration(color: Color(0xFF00FF00)),
        ),
      );

      expect(after, same(before));
      expect(_backgrounds(tester).single?.color, const Color(0xFF00FF00));
    });

    testWidgets('keeps a state-only width out of the box tween', (
      tester,
    ) async {
      final (_ProbeState before, _ProbeState after) = await flipWith(
        tester,
        'duration-200 bg-white selected:w-20',
      );

      // An unbounded idle box tweened to a finite one would assert.
      expect(tester.takeException(), isNull);
      expect(after, same(before));
      expect(tester.getSize(find.byType(WDiv)), const Size(40, 20));
    });

    testWidgets('reads focus: as a state under a screen named focus', (
      tester,
    ) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(screens: const {'focus': 4000}),
            child: Scaffold(
              body: Center(
                child: WDiv(
                  className: 'focus:p-4',
                  child: _Probe(focusNode: node),
                ),
              ),
            ),
          ),
        ),
      );
      final _ProbeState before = tester.state<_ProbeState>(find.byType(_Probe));

      node.requestFocus();
      await tester.pump();

      expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before));
      expect(_inset(tester), const Offset(16, 16));
    });

    for (final String className in [
      'selected:duration-300 selected:w-20',
      'duration-200 selected:w-10',
      'bg-white duration-200 selected:w-10',
      'selected:duration-200 selected:max-w-sm',
      'duration-200 selected:h-10',
      'duration-200 selected:max-h-20',
      'w-10 duration-200 selected:max-w-sm selected:w-auto',
    ]) {
      testWidgets('tweens no unbounded size under $className', (tester) async {
        final (_ProbeState before, _ProbeState after) = await flipWith(
          tester,
          className,
        );

        expect(after, same(before));
      });
    }

    // Every idle and selected size on one axis, with and without a full size
    // on the other, under an always-on and a state-scoped `duration-*`. A
    // full factor tightens its axis to an infinite size, so it may never
    // tween against a finite bound (`min-w-10 h-full selected:w-full`, and
    // `w-full selected:w-1/2 h-full` on master too). `w-screen` and the
    // `min-*-full` sizes are left out: against `max-w-sm` they build bounds
    // whose minimum passes the maximum, which throws with no state at all.
    testWidgets('tweens no infinite bound against a finite one', (
      tester,
    ) async {
      const List<String> widths = [
        '',
        'w-10',
        'w-full',
        'w-1/2',
        'min-w-10',
        'max-w-sm',
      ];
      const List<String> heights = [
        '',
        'h-10',
        'h-full',
        'h-1/2',
        'min-h-10',
        'max-h-20',
      ];
      final List<String> thrown = [];
      final List<String> tweened = [];

      for (final (List<String> sizes, String other) in [
        (widths, 'h-full'),
        (heights, 'w-full'),
      ]) {
        for (final String idle in sizes) {
          for (final String active in sizes) {
            for (final String extra in ['', other]) {
              for (final String duration in [
                'duration-200',
                'selected:duration-200',
              ]) {
                final String className = [
                  'bg-white',
                  duration,
                  idle,
                  if (active.isNotEmpty) 'selected:$active',
                  extra,
                ].where((String token) => token.isNotEmpty).join(' ');
                final Key key = UniqueKey();
                Widget build(Set<String> states) => wrapWithTheme(
                  SizedBox(
                    width: 400,
                    height: 300,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: WDiv(
                        key: key,
                        className: className,
                        states: states,
                        child: const SizedBox(width: 10, height: 10),
                      ),
                    ),
                  ),
                );
                bool threw = false;
                bool moved = false;
                Future<void> flip(Set<String> states) async {
                  final Size from = tester.getSize(find.byKey(key));
                  await tester.pumpWidget(build(states));
                  threw |= tester.takeException() != null;
                  await tester.pump(const Duration(milliseconds: 100));
                  threw |= tester.takeException() != null;
                  final Size mid = tester.getSize(find.byKey(key));
                  await tester.pump(const Duration(milliseconds: 300));
                  threw |= tester.takeException() != null;
                  final Size to = tester.getSize(find.byKey(key));
                  moved |=
                      (from.width != to.width &&
                          mid.width != from.width &&
                          mid.width != to.width) ||
                      (from.height != to.height &&
                          mid.height != from.height &&
                          mid.height != to.height);
                }

                await tester.pumpWidget(build(const {}));
                threw |= tester.takeException() != null;
                await flip(const {'selected'});
                await flip(const {});
                if (threw) thrown.add(className);
                if (moved) tweened.add(className);
              }
            }
          }
        }
      }

      expect(thrown, isEmpty);
      // Finite bounds that tween on master still tween.
      expect(
        tweened,
        containsAll([
          'bg-white duration-200 max-w-sm selected:min-w-10',
          'bg-white duration-200 max-w-sm selected:min-w-10 h-full',
          'bg-white duration-200 max-w-sm selected:w-full h-full',
          'bg-white duration-200 selected:min-w-10 h-full',
          'bg-white duration-200 max-h-20 selected:min-h-10',
          'bg-white duration-200 max-h-20 selected:min-h-10 w-full',
          'bg-white duration-200 selected:min-h-10 w-full',
        ]),
      );
    });

    for (final String className in [
      'min-w-10 h-full selected:duration-200 selected:w-full',
      'bg-white duration-200 min-w-10 h-full selected:w-full',
      'bg-white duration-200 h-full w-full selected:w-1/2',
    ]) {
      testWidgets('switches the bounds of $className at once', (tester) async {
        final (_ProbeState before, _ProbeState after) = await flipWith(
          tester,
          className,
        );

        expect(after, same(before));
      });
    }

    testWidgets('switches at once when a base style and a state both size it', (
      tester,
    ) async {
      final (_ProbeState before, _ProbeState after) = await flipWith(
        tester,
        'selected:w-full selected:duration-200',
        style: const WindStyle(
          constraints: BoxConstraints(minWidth: 40),
          heightFactor: 1,
        ),
      );

      expect(after, same(before));
    });

    testWidgets('still tweens bounds every state sets on the same axes', (
      tester,
    ) async {
      Widget build(Set<String> states) => wrapWithTheme(
        WDiv(
          className: 'w-10 h-10 bg-white duration-200 selected:w-20',
          states: states,
          child: const SizedBox(width: 8, height: 8),
        ),
      );
      BoxConstraints? tweened() => tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer))
          .constraints;

      // The constraints stay on the `AnimatedContainer`, as on master, so
      // they tween from 40 to 80 wide.
      await tester.pumpWidget(build(const {}));
      expect(tweened()?.maxWidth, 40);
      await tester.pumpWidget(build(const {'selected'}));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tweened()?.maxWidth, 80);
      expect(tester.getSize(find.byType(WDiv)).width, 80);
    });

    for (final (String className, Set<String> live) in [
      ('a:b:ring-2 c:ring-0', const {'a', 'b'}),
      ('a:ring-red-500 b:ring-4', const {'a', 'b'}),
      ('a:border-2 b:border-red-500', const {'a', 'b'}),
      ('border-0 a:border-2 b:p-1', const {'a', 'b'}),
      ('ios:ring-2', const {'ios'}),
    ]) {
      testWidgets('holds what $className draws under $live', (tester) async {
        final (_ProbeState before, _ProbeState after) = await flipWith(
          tester,
          className,
          live: live,
        );

        expect(after, same(before));
      });
    }

    testWidgets('writes no shape parse into the style cache', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'p-2 hover:bg-gray-100 focus:ring-2 a:b:p-4',
            child: SizedBox(width: 10, height: 10),
          ),
        ),
      );

      // The div's own style is the one entry.
      expect(WindParser.cacheSize, 1);
      expect(WindParser.debugShapeParseCount, 4);
    });

    testWidgets('runs no shape parse on a warm build', (tester) async {
      const String className =
          'p-2 hover:bg-gray-100 focus:ring-2 '
          'disabled:opacity-50 selected:bg-blue-500';
      Widget build(WindStyle? style, Set<String> states) => wrapWithTheme(
        WDiv(
          className: className,
          style: style,
          states: states,
          child: const SizedBox(width: 10, height: 10),
        ),
      );

      await tester.pumpWidget(build(null, const {}));
      final int cold = WindParser.debugShapeParseCount;
      expect(cold, greaterThan(0));

      await tester.pumpWidget(build(null, const {'selected'}));
      await tester.pumpWidget(build(null, const {}));
      await tester.pumpWidget(
        build(const WindStyle(padding: EdgeInsets.all(4)), const {}),
      );
      await tester.pumpWidget(
        build(const WindStyle(margin: EdgeInsets.all(4)), const {'selected'}),
      );

      expect(WindParser.debugShapeParseCount, cold);
    });

    testWidgets('runs no shape parse when a screen className resizes', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      Widget build() => wrapWithTheme(
        const WDiv(
          className: 'h-screen hover:bg-gray-100 focus:ring-2',
          child: SizedBox(width: 10, height: 10),
        ),
      );

      await tester.pumpWidget(build());
      final int cold = WindParser.debugShapeParseCount;
      expect(cold, greaterThan(0));

      await tester.pumpWidget(build());
      // Two sizes inside the default view's breakpoint: only the size moves.
      tester.view.physicalSize = const Size(2340, 1700);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(2370, 1650);
      await tester.pumpAndSettle();

      expect(WindParser.debugShapeParseCount, cold);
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
