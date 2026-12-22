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

/// The states a descendant of an anchor resolves its classes with.
class _Probe extends StatelessWidget {
  const _Probe({super.key});

  @override
  Widget build(BuildContext context) {
    final bool pressed =
        WindAnchorStateProvider.of(context)?.isPressed ?? false;

    return SizedBox(
      width: 100,
      height: 40,
      child: Text(pressed ? 'pressed' : 'idle'),
    );
  }
}

void main() {
  setUp(WindParser.clearCache);

  Finder pressed() => find.text('pressed');

  Future<TestGesture> hold(WidgetTester tester, Finder target) async {
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(target),
    );
    await tester.pump();

    return gesture;
  }

  Color? background(WidgetTester tester, Key key) {
    final Finder box = find.descendant(
      of: find.byKey(key),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container && widget.decoration is BoxDecoration ||
            widget is DecoratedBox && widget.decoration is BoxDecoration,
      ),
    );
    final Widget widget = tester.widget(box.first);

    return switch (widget) {
      Container(:final BoxDecoration decoration) => decoration.color,
      DecoratedBox(:final BoxDecoration decoration) => decoration.color,
      _ => null,
    };
  }

  group('WAnchor press', () {
    testWidgets('is on while a tappable anchor is held', (tester) async {
      int taps = 0;
      await tester.pumpWidget(
        wrapWithTheme(WAnchor(onTap: () => taps++, child: const _Probe())),
      );
      expect(pressed(), findsNothing);

      final TestGesture gesture = await hold(tester, find.byType(_Probe));
      expect(pressed(), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(pressed(), findsNothing);
      expect(taps, 1);
    });

    testWidgets('reaches a styled div and a text inside the anchor', (
      tester,
    ) async {
      const Key box = Key('box');
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: const WDiv(
              key: box,
              className: 'p-4 bg-white active:bg-gray-100',
              child: WText('Row', className: 'text-black active:text-red-500'),
            ),
          ),
        ),
      );
      final Color? textAtRest = tester
          .widget<Text>(find.text('Row'))
          .style
          ?.color;

      final TestGesture gesture = await hold(tester, find.byKey(box));

      expect(background(tester, box), const Color(0xfff3f4f6));
      expect(
        tester.widget<Text>(find.text('Row')).style?.color,
        isNot(textAtRest),
      );

      await gesture.up();
      await tester.pump();
      expect(background(tester, box), const Color(0xffffffff));
    });

    testWidgets('rebuilds only what names active:, an alias included', (
      tester,
    ) async {
      WindPerfCounters.enabled = true;
      addTearDown(() => WindPerfCounters.enabled = false);
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(
              aliases: const {
                'row': 'p-4 active:bg-gray-100',
                'plain': 'p-4 bg-white',
              },
            ),
            child: Scaffold(
              body: WAnchor(
                onTap: () {},
                child: const Column(
                  children: [
                    WText('Title', className: 'text-lg'),
                    WDiv(className: 'plain hover:bg-gray-50'),
                    WDiv(className: 'p-2'),
                    WCheckbox(value: true),
                    WDiv(className: 'row'),
                    WText('Press', className: 'active:text-red-500'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      WindPerfCounters.reset();

      final TestGesture gesture = await hold(tester, find.text('Title'));

      expect(WindPerfCounters.widgetBuilds['WDiv'], 1);
      expect(WindPerfCounters.widgetBuilds['WText'], 1);
      expect(WindPerfCounters.widgetBuilds['WCheckbox'], isNull);
      await gesture.up();
      await tester.pump();
    });

    testWidgets('a div that rebuilds while held does not keep the press', (
      tester,
    ) async {
      final ValueNotifier<String> classes = ValueNotifier('p-4');
      addTearDown(classes.dispose);
      const Key box = Key('box');
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: ValueListenableBuilder<String>(
              valueListenable: classes,
              builder: (_, value, _) =>
                  WDiv(key: box, className: value, child: const _Probe()),
            ),
          ),
        ),
      );
      final TestGesture gesture = await hold(tester, find.byType(_Probe));

      classes.value = 'p-4 bg-white active:bg-gray-100';
      await tester.pump();
      expect(background(tester, box), const Color(0xfff3f4f6));

      await gesture.up();
      await tester.pump();
      expect(background(tester, box), const Color(0xffffffff));
    });

    testWidgets('a button inside a card presses the card too', (tester) async {
      const Key card = Key('card');
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _Probe(key: card),
                WButton(onTap: () {}, child: const Text('Buy')),
              ],
            ),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.text('Buy'));
      await tester.pump(const Duration(milliseconds: 150));

      expect(
        find.descendant(of: find.byKey(card), matching: pressed()),
        findsOneWidget,
      );
      await gesture.up();
      await tester.pump();
      expect(pressed(), findsNothing);
    });

    testWidgets('stays off where nothing can be tapped', (tester) async {
      const Key box = Key('box');
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            key: box,
            className: 'p-4 bg-white active:bg-gray-100',
            child: _Probe(),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.byKey(box));

      expect(background(tester, box), const Color(0xffffffff));
      await gesture.up();
    });

    testWidgets('an inner control does not take the press of the card', (
      tester,
    ) async {
      const Key inner = Key('inner');
      const Key outer = Key('outer');
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _Probe(key: outer),
                WAnchor(
                  onTap: () {},
                  child: const _Probe(key: inner),
                ),
              ],
            ),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.byKey(outer));
      await tester.pump(const Duration(milliseconds: 150));

      expect(
        find.descendant(of: find.byKey(outer), matching: pressed()),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byKey(inner), matching: pressed()),
        findsNothing,
      );
      await gesture.up();
    });

    testWidgets('a disabled control in a held card shows no press', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Card'),
                WAnchor(isDisabled: true, child: _Probe()),
              ],
            ),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.text('Card'));
      expect(pressed(), findsNothing);

      await gesture.up();
    });

    testWidgets('ends when the finger starts a scroll', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          ListView(
            children: [
              WAnchor(onTap: () {}, child: const _Probe()),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.byType(_Probe));
      await tester.pump(const Duration(milliseconds: 150));
      expect(pressed(), findsOneWidget);

      await gesture.moveBy(const Offset(0, -60));
      await tester.pump();
      expect(pressed(), findsNothing);
      await gesture.up();
    });

    testWidgets('lasts through a long press', (tester) async {
      int longPresses = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            onLongPress: () => longPresses++,
            child: const _Probe(),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.byType(_Probe));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(longPresses, 1);
      expect(pressed(), findsOneWidget);

      await gesture.up();
      await tester.pump();
      expect(pressed(), findsNothing);
    });

    testWidgets('leaves the tap of the row to the row under a long press', (
      tester,
    ) async {
      int rowTaps = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () => rowTaps++,
            child: WAnchor(onLongPress: () {}, child: const _Probe()),
          ),
        ),
      );

      final TestGesture gesture = await hold(tester, find.byType(_Probe));
      expect(pressed(), findsOneWidget);
      await gesture.up();
      await tester.pump();

      expect(pressed(), findsNothing);
      expect(rowTaps, 1);
    });

    for (final bool scrolls in [false, true]) {
      testWidgets('ends when the anchor is disabled under the finger '
          '(${scrolls ? 'in a list' : 'alone'})', (tester) async {
        Widget build({required bool disabled}) {
          final Widget anchor = WAnchor(
            onTap: () {},
            isDisabled: disabled,
            child: const _Probe(),
          );

          return wrapWithTheme(scrolls ? ListView(children: [anchor]) : anchor);
        }

        await tester.pumpWidget(build(disabled: false));
        final TestGesture gesture = await hold(tester, find.byType(_Probe));
        await tester.pump(const Duration(milliseconds: 150));
        expect(pressed(), findsOneWidget);

        await tester.pumpWidget(build(disabled: true));
        expect(pressed(), findsNothing);
        await gesture.up();

        await tester.pumpWidget(build(disabled: false));
        expect(pressed(), findsNothing);
      });
    }

    for (final bool dropsTap in [true, false]) {
      testWidgets('ends when the anchor swaps its '
          '${dropsTap ? 'tap for a long press' : 'long press for a tap'} '
          'under the finger', (tester) async {
        Widget build({required bool taps}) => wrapWithTheme(
          WAnchor(
            onTap: taps ? () {} : null,
            onLongPress: taps ? null : () {},
            child: const _Probe(),
          ),
        );

        await tester.pumpWidget(build(taps: dropsTap));
        final TestGesture gesture = await hold(tester, find.byType(_Probe));
        await tester.pump(const Duration(milliseconds: 700));
        expect(pressed(), findsOneWidget);

        await tester.pumpWidget(build(taps: !dropsTap));
        await gesture.up();
        await tester.pump();
        expect(pressed(), findsNothing);
      });
    }

    testWidgets('survives the anchor leaving the tree under the finger', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          ListView(
            children: [WAnchor(onTap: () {}, child: const _Probe())],
          ),
        ),
      );
      final TestGesture gesture = await hold(tester, find.byType(_Probe));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.pumpWidget(wrapWithTheme(const SizedBox()));
      await gesture.up();

      expect(tester.takeException(), isNull);
    });
  });
}
