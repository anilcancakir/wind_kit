import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Tests for the flex child tokens `grow`, `grow-0`, `basis-*`, the corrected
/// `flex-none` (CSS `flex: 0 0 auto`: no grow AND no shrink), and a flex child
/// class on a widget that wraps itself in an anchor.
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: child),
    ),
  );
}

/// A 300 x 300 box around [child], so a share of it is a round number.
Widget inBox(Widget child) {
  return wrapWithTheme(
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 300, height: 300, child: child),
    ),
  );
}

/// Counts the times it was mounted, so a remount is visible.
class _Mounted extends StatefulWidget {
  const _Mounted();

  @override
  State<_Mounted> createState() => _MountedState();
}

class _MountedState extends State<_Mounted> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// A widget of an app, whose flex class a row cannot read.
class _Cell extends StatelessWidget {
  const _Cell({super.key});

  @override
  Widget build(BuildContext context) => const WDiv(className: 'flex-1 h-10');
}

/// A widget of an app that hands its className to a div the row cannot see.
class _Classed extends StatelessWidget {
  const _Classed({super.key, required this.className});

  final String className;

  @override
  Widget build(BuildContext context) => WDiv(className: className);
}

/// A div that counts how often its parent asks for its anchor states.
class _CountingDiv extends WDiv {
  const _CountingDiv({super.className});

  static int asked = 0;

  @override
  Set<String> Function()? anchoredFlexStates(BuildContext context) {
    asked++;

    return super.anchoredFlexStates(context);
  }
}

Future<TestGesture> hover(WidgetTester tester, Finder finder) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  await gesture.addPointer(location: const Offset(700, 500));
  addTearDown(gesture.removePointer);
  await gesture.moveTo(tester.getCenter(finder));
  await tester.pump();

  return gesture;
}

/// Sets the window to [width] logical pixels wide for the rest of the test.
void useViewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Wider than a 300 px row in the test font.
const String longLabel = 'A label far too long for one narrow row';

/// The background colours painted under [finder].
Iterable<Color?> colorsUnder(WidgetTester tester, Finder finder) => tester
    .widgetList<DecoratedBox>(
      find.descendant(of: finder, matching: find.byType(DecoratedBox)),
    )
    .map((DecoratedBox box) => (box.decoration as BoxDecoration).color);

void main() {
  setUp(WindParser.clearCache);

  group('a flex child class beside a state class', () {
    const Key first = Key('first');
    const Key second = Key('second');

    for (final String state in const ['focus', 'hover', 'active']) {
      testWidgets('flex-1 with $state: takes the free share of a row', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row w-full',
              children: [
                WDiv(
                  key: first,
                  className: 'flex-1 h-10 $state:bg-blue-500',
                  child: const SizedBox(),
                ),
                const WDiv(className: 'w-25 h-10', child: SizedBox()),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 200);
      });

      testWidgets('two flex-1 $state: boxes share a row evenly', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row w-full',
              children: [
                WDiv(
                  key: first,
                  className: 'flex-1 h-10 $state:bg-blue-500',
                  child: const SizedBox(),
                ),
                WDiv(
                  key: second,
                  className: 'flex-1 h-10 $state:bg-blue-500',
                  child: const SizedBox(),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 150);
        expect(tester.getSize(find.byKey(second)).width, 150);
      });

      testWidgets('flex-1 with $state: takes the free share of a column', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-col h-full',
              children: [
                WDiv(
                  key: first,
                  className: 'flex-1 $state:bg-blue-500',
                  child: const SizedBox(),
                ),
                const WDiv(className: 'h-25', child: SizedBox()),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).height, 200);
      });
    }

    testWidgets('the Expanded sits outside the anchor', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [WDiv(className: 'flex-1 h-10 hover:bg-blue-500')],
          ),
        ),
      );

      expect(
        find.ancestor(
          of: find.byType(WAnchor),
          matching: find.byType(Expanded),
        ),
        findsOneWidget,
      );
      expect(find.byType(Expanded), findsOneWidget);
    });

    testWidgets('hover still styles the box and keeps its share and State', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WDiv(
                key: first,
                className: 'flex-1 h-10 bg-red-500 hover:bg-blue-500',
                child: _Mounted(),
              ),
              WDiv(className: 'w-25 h-10'),
            ],
          ),
        ),
      );
      final State before = tester.state(find.byType(_Mounted));
      final Iterable<Color?> resting = colorsUnder(
        tester,
        find.byKey(first),
      ).toList();

      await hover(tester, find.byKey(first));

      expect(tester.takeException(), isNull);
      expect(colorsUnder(tester, find.byKey(first)), isNot(resting));
      expect(tester.getSize(find.byKey(first)).width, 200);
      expect(tester.state(find.byType(_Mounted)), same(before));
    });

    testWidgets('keyboard focus still styles the box', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WDiv(
                key: first,
                className: 'flex-1 h-10 bg-red-500 focus:bg-blue-500',
              ),
            ],
          ),
        ),
      );
      final Iterable<Color?> resting = colorsUnder(
        tester,
        find.byKey(first),
      ).toList();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(colorsUnder(tester, find.byKey(first)), isNot(resting));
      expect(tester.getSize(find.byKey(first)).width, 300);
    });

    testWidgets('flex weights apply', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WDiv(key: first, className: 'flex-2 h-10 hover:bg-blue-500'),
              WDiv(key: second, className: 'grow h-10 hover:bg-blue-500'),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 200);
      expect(tester.getSize(find.byKey(second)).width, 100);
    });

    for (final String token in const [
      'flex-auto',
      'flex-initial',
      'shrink',
      'flex-loose-2',
    ]) {
      testWidgets('$token with hover: is a loose child of its row', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  className: '$token h-10 hover:bg-blue-500',
                  child: const SizedBox(width: 40),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Flexible), findsOneWidget);
      });
    }

    testWidgets('self-* and order-* apply with a state class', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row h-full',
            children: [
              WDiv(key: first, className: 'w-10 h-10 hover:bg-blue-500'),
              WDiv(
                key: second,
                className: 'order-first self-end w-10 h-10 hover:bg-blue-500',
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(find.byKey(second)).dx, 0);
      expect(tester.getBottomLeft(find.byKey(first)).dy, 40);
      expect(tester.getBottomLeft(find.byType(WAnchor).first).dy, 300);
    });

    testWidgets('md:flex-1 follows the breakpoint', (tester) async {
      const Widget row = WDiv(
        className: 'flex flex-row',
        children: [
          WDiv(key: first, className: 'md:flex-1 w-10 h-10 hover:bg-blue-500'),
        ],
      );

      // The default test surface is 800 wide, above md.
      await tester.pumpWidget(inBox(row));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);

      tester.view.physicalSize = const Size(400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(inBox(row));

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 40);
    });

    testWidgets('a state class behind a breakpoint keeps the share', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WDiv(key: first, className: 'flex-1 h-10 md:hover:bg-blue-500'),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
    });

    for (final String state in const ['hover', 'focus', 'active']) {
      testWidgets('$state:flex-1 is not followed and never throws', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  key: first,
                  className: 'w-10 h-10 $state:flex-1',
                  child: const _Mounted(),
                ),
              ],
            ),
          ),
        );
        final State before = tester.state(find.byType(_Mounted));

        await hover(tester, find.byKey(first));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 40);
        expect(tester.state(find.byType(_Mounted)), same(before));
      });
    }

    testWidgets('a custom state of the div itself turns the share on', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WDiv(
                key: first,
                className: 'w-10 h-10 selected:flex-1 hover:bg-blue-500',
                states: {'selected'},
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
    });

    for (final String extra in const [
      'hover:opacity-50 opacity-80',
      'selected:opacity-50',
      'hover:bg-blue-500 cursor-pointer',
      'opacity-50',
    ]) {
      testWidgets('flex-1 beside "$extra" keeps the Expanded outermost', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  key: first,
                  className: 'flex-1 h-10 $extra',
                  states: const {'selected'},
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 300);
      });
    }

    testWidgets('a scrollable row gets no Expanded', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row overflow-x-auto',
            children: [WDiv(className: 'flex-1 w-10 h-10 hover:bg-blue-500')],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Expanded), findsNothing);
    });

    testWidgets('a lifted child of a relative row keeps its share', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'relative flex flex-row w-full',
            children: [
              WDiv(key: first, className: 'flex-1 h-10 z-10 hover:bg-blue-500'),
              WDiv(className: 'w-25 h-10'),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 200);
    });

    testWidgets('a div outside a flex is unchanged', (tester) async {
      await tester.pumpWidget(
        inBox(
          const Center(
            child: WDiv(key: first, className: 'w-20 h-10 hover:bg-blue-500'),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)), const Size(80, 40));
      expect(find.byType(Expanded), findsNothing);
      expect(find.byType(Flexible), findsNothing);
    });
  });

  group('a flex child class under a WAnchor', () {
    const Key first = Key('first');
    const Key second = Key('second');

    testWidgets('two tappable boxes share a row and answer a press', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                onTap: () => taps++,
                child: const WDiv(
                  key: first,
                  className: 'flex-1 h-10 bg-red-500 active:bg-blue-500',
                ),
              ),
              WAnchor(
                onTap: () => taps++,
                child: const WDiv(key: second, className: 'flex-1 h-10'),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 150);
      expect(tester.getSize(find.byKey(second)).width, 150);

      final Iterable<Color?> resting = colorsUnder(
        tester,
        find.byKey(first),
      ).toList();
      final TestGesture press = await tester.startGesture(
        tester.getCenter(find.byKey(first)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(colorsUnder(tester, find.byKey(first)), isNot(resting));
      await press.up();
      await tester.pump();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a justify-between sibling keeps its own width', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-row justify-between',
            children: [
              WAnchor(
                onTap: () {},
                child: const WDiv(key: first, className: 'flex-1 h-10'),
              ),
              const SizedBox(width: 40, height: 10),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 260);
    });

    testWidgets('a loose child in a justify-between row is wrapped once', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-row justify-between overflow-hidden',
            children: [
              WAnchor(
                onTap: () {},
                child: const WDiv(className: 'flex-initial w-10 h-10'),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Flexible), findsOneWidget);
    });

    for (final String direction in const ['flex-row', 'flex-col h-full']) {
      testWidgets('a WText with flex-1 under an anchor, $direction', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex $direction',
              children: [
                WAnchor(
                  onTap: () {},
                  child: const WText('Label', className: 'flex-1'),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(Expanded), findsOneWidget);
      });
    }

    testWidgets('hover on the anchor keeps the child State', (tester) async {
      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                onTap: () {},
                child: const WDiv(
                  key: first,
                  className: 'flex-1 h-10 hover:bg-blue-500',
                  child: _Mounted(),
                ),
              ),
            ],
          ),
        ),
      );
      final State before = tester.state(find.byType(_Mounted));

      await hover(tester, find.byKey(first));

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
      expect(tester.state(find.byType(_Mounted)), same(before));
    });

    testWidgets('a disabled anchor turns disabled:flex-1 on', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                isDisabled: true,
                child: WDiv(key: first, className: 'w-10 h-10 disabled:flex-1'),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
    });

    testWidgets('a tv:focus: div under an anchor keeps its share', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                states: {'tv'},
                child: WDiv(
                  key: first,
                  className: 'flex-1 h-10 tv:focus:ring-2',
                ),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
    });

    testWidgets('a flex set by a style or an alias counts too', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(aliases: const {'share': 'flex-1'}),
            child: const Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: WDiv(
                  className: 'flex flex-row',
                  children: [
                    WDiv(key: first, className: 'share h-10 hover:bg-blue-500'),
                    WDiv(
                      key: second,
                      className: 'h-10 hover:bg-blue-500',
                      style: WindStyle(flex: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 150);
      expect(tester.getSize(find.byKey(second)).width, 150);
    });

    testWidgets('WTabs share their list with flex-1', (tester) async {
      await tester.pumpWidget(
        inBox(
          WTabs(
            tabs: const ['One', 'Two'],
            selectedIndex: 0,
            onChanged: (_) {},
            listClassName: 'flex flex-row',
            tabClassName: 'flex-1 hover:bg-blue-500',
            panelBuilder: (_) => const SizedBox(),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Expanded), findsNWidgets(2));
    });

    for (final (String name, Widget control) in <(String, Widget)>[
      (
        'WCheckbox',
        WCheckbox(value: true, onChanged: (_) {}, className: 'flex-1'),
      ),
      (
        'WRadio',
        WRadio<int>(
          value: 1,
          groupValue: 1,
          onChanged: (_) {},
          className: 'flex-1 h-10',
        ),
      ),
      (
        'WSwitch',
        WSwitch(value: true, onChanged: (_) {}, className: 'flex-1 h-10'),
      ),
    ]) {
      testWidgets('$name with flex-1 takes the row', (tester) async {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row justify-between',
              children: [control, const SizedBox(width: 40, height: 10)],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byWidget(control)).width, 260);
      });
    }
  });

  group('a flex class that is off under a WAnchor', () {
    const Key first = Key('first');

    final Map<String, Widget Function()> children = <String, Widget Function()>{
      'WText md:flex-1': () => const WText(longLabel, className: 'md:flex-1'),
      'WDiv md:flex-1': () =>
          const WDiv(className: 'md:flex-1 p-1', child: WText(longLabel)),
      'WDiv hover:flex-1': () =>
          const WDiv(className: 'hover:flex-1 p-1', child: WText(longLabel)),
      'WDiv disabled:flex-1': () =>
          const WDiv(className: 'disabled:flex-1 p-1', child: WText(longLabel)),
      'WDiv selected:flex-1': () =>
          const WDiv(className: 'selected:flex-1 p-1', child: WText(longLabel)),
    };

    for (final String row in const ['justify-between', 'overflow-hidden']) {
      for (final MapEntry<String, Widget Function()> entry
          in children.entries) {
        testWidgets('${entry.key} shrinks in a $row row', (tester) async {
          useViewport(tester, 390);
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: 'flex flex-row $row',
                children: [
                  WAnchor(key: first, onTap: () {}, child: entry.value()),
                  WAnchor(onTap: () {}, child: entry.value()),
                ],
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byKey(first)).width, 150);
        });
      }

      testWidgets('WTabs with md:flex-1 shrink in a $row list', (tester) async {
        useViewport(tester, 390);
        await tester.pumpWidget(
          inBox(
            WTabs(
              tabs: const [longLabel, longLabel],
              selectedIndex: 0,
              onChanged: (_) {},
              listClassName: 'flex flex-row $row',
              tabClassName: 'p-1 md:flex-1',
              panelBuilder: (_) => const SizedBox(),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(WAnchor).first).width, 150);
      });
    }

    for (final MapEntry<String, Widget Function()> entry
        in <String, Widget Function()>{
          'WText md:flex-1': () => const WText('Go', className: 'md:flex-1'),
          'WDiv md:flex-1': () =>
              const WDiv(className: 'md:flex-1 p-1', child: WText('Go')),
        }.entries) {
      testWidgets('${entry.key} is stretched in a column', (tester) async {
        useViewport(tester, 390);
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-col',
              children: [
                WAnchor(key: first, onTap: () {}, child: entry.value()),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 300);
      });
    }

    for (final MapEntry<String, Widget Function()> entry
        in <String, Widget Function()>{
          'WText flex-1': () => const WText('Go', className: 'flex-1'),
          'WDiv flex-1': () =>
              const WDiv(className: 'flex-1 p-1', child: WText('Go')),
        }.entries) {
      testWidgets('${entry.key} is stretched in a scrolling column', (
        tester,
      ) async {
        useViewport(tester, 390);
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-col overflow-y-auto',
              children: [
                WAnchor(key: first, onTap: () {}, child: entry.value()),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 300);
      });
    }

    testWidgets('a style flex is not stretched into a ParentDataWidget', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-col h-full',
            children: [
              WAnchor(
                key: first,
                onTap: () {},
                child: const WDiv(style: WindStyle(flex: 1)),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).height, 300);
    });

    testWidgets('md:flex-1 takes its share from md on', (tester) async {
      final Widget row = inBox(
        WDiv(
          className: 'flex flex-row justify-between',
          children: [
            WAnchor(
              key: first,
              onTap: () {},
              child: const WText('Go', className: 'md:flex-1'),
            ),
            const SizedBox(width: 40, height: 10),
          ],
        ),
      );

      useViewport(tester, 900);
      await tester.pumpWidget(row);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 260);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(row);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, lessThan(150));
    });

    testWidgets('an anchor state the div cannot see gives it no share', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                states: {'selected'},
                child: WDiv(
                  key: first,
                  className: 'w-10 h-10 selected:flex-1 hover:bg-red-500',
                ),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 40);
    });

    testWidgets('an anchor state the div sees gives it a share', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-row',
            children: [
              WAnchor(
                states: {'selected'},
                child: WDiv(key: first, className: 'w-10 h-10 selected:flex-1'),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 300);
    });
  });

  group('a flex class that is off counts for nothing', () {
    const Key first = Key('first');
    const Key second = Key('second');

    /// The children a row or a column judges, each by the class it is given.
    final Map<String, Widget Function(String)> boxes =
        <String, Widget Function(String)>{
          'WDiv': (String classes) => WDiv(
            key: first,
            className: classes,
            child: const WText(longLabel),
          ),
          'WText': (String classes) =>
              WText(longLabel, key: first, className: classes),
          'WDiv with hover:': (String classes) => WDiv(
            key: first,
            className: '$classes hover:bg-red-500',
            child: const WText(longLabel),
          ),
          'WAnchor > WDiv': (String classes) => WAnchor(
            key: first,
            child: WDiv(className: classes, child: const WText(longLabel)),
          ),
          'WAnchor > WText': (String classes) => WAnchor(
            key: first,
            child: WText(longLabel, className: classes),
          ),
        };

    /// A row of [parent] with [child] and a text too long for it.
    Widget rowOf(String parent, Widget child, {Set<String>? states}) => inBox(
      WAnchor(
        states: states,
        child: WDiv(
          className: 'flex flex-row $parent',
          children: [
            child,
            const WText(longLabel, key: second),
          ],
        ),
      ),
    );

    for (final MapEntry<String, Widget Function(String)> box in boxes.entries) {
      for (final (String classes, double window) in <(String, double)>[
        ('md:flex-1', 390),
        ('md:shrink', 390),
        ('disabled:flex-1', 390),
        ('selected:flex-1', 390),
        ('flex-1 grow-0', 390),
        ('absolute flex-1', 390),
        ('flex-1 md:grow-0', 900),
      ]) {
        for (final String parent in const [
          'justify-between',
          'overflow-hidden',
        ]) {
          testWidgets('${box.key} "$classes" shrinks at $window, $parent', (
            tester,
          ) async {
            useViewport(tester, window);
            await tester.pumpWidget(rowOf(parent, box.value(classes)));

            expect(tester.takeException(), isNull);
            expect(tester.getSize(find.byKey(first)).width, 150);
            expect(tester.getSize(find.byKey(second)).width, 150);
          });
        }
      }

      for (final (String classes, double window) in <(String, double)>[
        ('flex-1 hidden', 390),
        ('flex-1 md:hidden', 900),
        ('flex-1 md:flex-none', 900),
      ]) {
        testWidgets(
          '${box.key} "$classes" leaves its sibling the shrink wrap',
          (tester) async {
            useViewport(tester, window);
            await tester.pumpWidget(
              inBox(
                WDiv(
                  className: 'flex flex-row justify-between',
                  children: [
                    switch (box.value(classes)) {
                      // A `flex-none` box keeps its width, so it needs a short one.
                      WDiv() => WDiv(
                        key: first,
                        className: classes,
                        child: const WText('Go'),
                      ),
                      WText() => WText('Go', key: first, className: classes),
                      final Widget anchored => anchored,
                    },
                    const WText(longLabel, key: second),
                  ],
                ),
              ),
            );

            expect(tester.takeException(), isNull);
            expect(
              tester.getSize(find.byKey(second)).width,
              lessThanOrEqualTo(300),
            );
          },
        );
      }

      testWidgets('${box.key} "md:flex-1" takes its share at 900', (
        tester,
      ) async {
        useViewport(tester, 900);
        for (final String parent in const [
          '',
          'justify-between',
          'overflow-hidden',
        ]) {
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: 'flex flex-row $parent',
                children: [
                  box.value('md:flex-1'),
                  const SizedBox(width: 40, height: 10),
                ],
              ),
            ),
          );

          expect(tester.takeException(), isNull, reason: parent);
          expect(tester.getSize(find.byKey(first)).width, 260, reason: parent);
        }
      });
    }

    for (final (String name, Widget Function(String) control)
        in <(String, Widget Function(String))>[
          (
            'WCheckbox',
            (String classes) => WCheckbox(
              key: first,
              value: true,
              onChanged: (_) {},
              className: classes,
            ),
          ),
          (
            'WRadio',
            (String classes) => WRadio<int>(
              key: first,
              value: 1,
              groupValue: 1,
              onChanged: (_) {},
              className: classes,
            ),
          ),
          (
            'WSwitch',
            (String classes) => WSwitch(
              key: first,
              value: true,
              onChanged: (_) {},
              className: classes,
            ),
          ),
          (
            'WButton',
            (String classes) => WButton(
              key: first,
              onTap: () {},
              className: classes,
              child: const WText('Go'),
            ),
          ),
          (
            'WDiv',
            (String classes) =>
                WDiv(key: first, className: classes, child: const WText('Go')),
          ),
        ]) {
      for (final String parent in const [
        '',
        'justify-between',
        'overflow-hidden',
      ]) {
        testWidgets('$name "md:flex-1 w-full" fills a "$parent" row at 390', (
          tester,
        ) async {
          useViewport(tester, 390);
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: 'flex flex-row $parent',
                children: [
                  control('md:flex-1 w-full h-10'),
                  const SizedBox(width: 40, height: 10),
                ],
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byKey(first)).width, 260);
        });
      }

      testWidgets('$name "md:flex-1 w-full" lets a long sibling shrink', (
        tester,
      ) async {
        useViewport(tester, 390);
        await tester.pumpWidget(
          rowOf('justify-between', control('md:flex-1 w-full h-10')),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 150);
        expect(tester.getSize(find.byKey(second)).width, 150);
      });

      testWidgets('$name shrinks with md:flex-1 off', (tester) async {
        useViewport(tester, 390);
        await tester.pumpWidget(
          rowOf('justify-between', control('md:flex-1 w-[250px] h-10')),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 150);
      });
    }

    testWidgets('a state of the enclosing anchor turns a WDiv class on', (
      tester,
    ) async {
      final Widget child = boxes['WDiv']!('selected:flex-1');

      await tester.pumpWidget(rowOf('overflow-hidden', child));
      expect(tester.takeException(), isNull);
      expect(find.byType(Expanded), findsNothing);

      await tester.pumpWidget(
        rowOf('overflow-hidden', child, states: const {'selected'}),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(Expanded), findsOneWidget);
    });

    testWidgets('a state of the enclosing anchor never reaches a WText', (
      tester,
    ) async {
      await tester.pumpWidget(
        rowOf(
          'overflow-hidden',
          boxes['WText']!('selected:flex-1'),
          states: const {'selected'},
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 150);
    });

    testWidgets('an alias and a style flex are wrapped once', (tester) async {
      for (final String parent in const [
        'flex flex-row justify-between',
        'flex flex-row overflow-hidden',
        'flex flex-col h-full',
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(aliases: const {'share': 'flex-1'}),
              child: Scaffold(
                body: SizedBox(
                  width: 300,
                  height: 300,
                  child: WDiv(
                    className: parent,
                    children: const [
                      WDiv(className: 'share h-10'),
                      WText('Go', className: 'share text-center'),
                      WDiv(style: WindStyle(flex: 1)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull, reason: parent);
        expect(find.byType(Expanded), findsNWidgets(3), reason: parent);
      }
    });

    for (final (String name, Widget Function(String) box)
        in <(String, Widget Function(String))>[
          (
            'WDiv',
            (String classes) =>
                WDiv(key: first, className: classes, child: const WText('Go')),
          ),
          (
            'WText',
            (String classes) =>
                WText('Go', key: first, className: '$classes text-center'),
          ),
          (
            'WButton',
            (String classes) => WButton(
              key: first,
              onTap: () {},
              className: classes,
              child: const WText('Go'),
            ),
          ),
          (
            'WAnchor > WDiv',
            (String classes) => WAnchor(
              key: first,
              child: WDiv(className: classes, child: const WText('Go')),
            ),
          ),
        ]) {
      for (final (String classes, double window) in <(String, double)>[
        ('md:flex-1', 390),
        ('flex-1 md:flex-none', 900),
      ]) {
        testWidgets('$name "$classes" is stretched in a column at $window', (
          tester,
        ) async {
          useViewport(tester, window);
          await tester.pumpWidget(
            inBox(WDiv(className: 'flex flex-col', children: [box(classes)])),
          );

          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byKey(first)).width, 300);
        });
      }
    }

    testWidgets('a direct child with an active class keeps its own width in a '
        'scrolling column', (tester) async {
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-col overflow-y-auto',
            children: [
              WDiv(key: first, className: 'flex-1', child: WText('Go')),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, lessThan(100));
    });

    testWidgets('a WInput whose flex-1 is off shrinks, and keeps its State', (
      tester,
    ) async {
      for (final String classes in const [
        'flex-1 md:flex-none',
        'flex-1 md:grow-0',
        'flex-1 md:flex-none w-full',
        'md:flex-1 w-full',
      ]) {
        Future<void> pumpAt(double window) async {
          useViewport(tester, window);
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: 'flex flex-row justify-between',
                children: [
                  WInput(key: first, className: classes),
                  const WText('ok'),
                ],
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: '$classes, $window');
        }

        await pumpAt(390);
        final State before = tester.state(find.byType(EditableText));

        await pumpAt(900);
        expect(tester.getSize(find.byKey(first)).width, 150, reason: classes);
        expect(tester.state(find.byType(EditableText)), before);

        await pumpAt(390);
        expect(tester.state(find.byType(EditableText)), before);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (String name, Widget input) in <(String, Widget)>[
      ('grow-0', const WInput(key: first, className: 'flex-1 grow-0')),
      (
        'disabled',
        const WInput(
          key: first,
          enabled: false,
          className: 'flex-1 disabled:flex-none',
        ),
      ),
      (
        'readonly',
        const WInput(
          key: first,
          readOnly: true,
          className: 'flex-1 readonly:flex-none',
        ),
      ),
      (
        'a custom state',
        const WInput(
          key: first,
          states: {'error'},
          className: 'flex-1 error:flex-none',
        ),
      ),
    ]) {
      testWidgets('a WInput whose flex-1 $name turns off shrinks', (
        tester,
      ) async {
        await tester.pumpWidget(rowOf('justify-between', input));

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 150);
        expect(tester.getSize(find.byKey(second)).width, 150);
      });
    }

    testWidgets('a WCard keeps its own wrapper beside a share that may end', (
      tester,
    ) async {
      for (final String classes in const ['flex-1 md:flex-none', 'flex-1']) {
        await tester.pumpWidget(
          inBox(
            WDiv(
              className: 'flex flex-row justify-between',
              children: [
                WCard(className: classes, child: const SizedBox(height: 10)),
                const WDiv(
                  className: 'flex-1 selected:hidden',
                  child: SizedBox(height: 10),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull, reason: classes);
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (String parent, String classes) in <(String, String)>[
      ('flex flex-col', 'md:flex-1'),
      ('flex flex-col', 'shrink md:hidden'),
      ('flex flex-row justify-between', 'md:flex-1 w-full'),
      ('flex flex-row overflow-hidden', 'flex-1 md:flex-none w-full'),
      ('flex flex-row overflow-hidden', 'flex-1 w-full md:w-10'),
    ]) {
      testWidgets('a WButton "$classes" keeps its child in $parent', (
        tester,
      ) async {
        Future<State> pumpAt(double window) async {
          useViewport(tester, window);
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: parent,
                children: [
                  WButton(
                    className: classes,
                    onTap: () {},
                    child: const _Mounted(),
                  ),
                  const WText('ok'),
                ],
              ),
            ),
          );
          expect(tester.takeException(), isNull);

          return tester.state(find.byType(_Mounted, skipOffstage: false));
        }

        final State before = await pumpAt(390);
        expect(await pumpAt(900), before);
        expect(await pumpAt(390), before);
      });
    }

    testWidgets('md:justify-between mounts nothing beside a flex class', (
      tester,
    ) async {
      for (final Widget child in const <Widget>[
        WDiv(className: 'flex-1 grow-0', child: _Mounted()),
        WDiv(className: 'dark:flex-1', child: _Mounted()),
        WDiv(className: 'absolute flex-1', child: _Mounted()),
        WInput(className: 'flex-1 md:flex-none w-20'),
        WCodeInput(
          length: 1,
          className: 'flex flex-row dark:flex-1',
          boxClassName: 'w-4 h-4',
        ),
      ]) {
        Future<List<State>> pumpAt(double window) async {
          useViewport(tester, window);
          await tester.pumpWidget(
            inBox(
              WDiv(
                className: 'flex flex-row md:justify-between',
                children: [
                  child,
                  const WDiv(child: _Mounted()),
                ],
              ),
            ),
          );
          expect(tester.takeException(), isNull, reason: '$child, $window');

          return [
            ...tester.stateList(find.byType(_Mounted)),
            ...tester.stateList(find.byType(EditableText)),
          ];
        }

        final List<State> before = await pumpAt(390);
        expect(before, hasLength(2), reason: '$child');
        expect(await pumpAt(900), before, reason: '$child');
        expect(await pumpAt(390), before, reason: '$child');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a sibling keeps its State when the growing child stops', (
      tester,
    ) async {
      for (final (String classes, Set<String> off) in <(String, Set<String>)>[
        ('flex-1 selected:hidden', {'selected'}),
        ('flex-1 selected:grow-0', {'selected'}),
        ('w-full selected:flex-1', {'selected'}),
      ]) {
        Widget row(Set<String> states) => inBox(
          WDiv(
            className: 'flex flex-row justify-between',
            children: [
              WDiv(className: classes, states: states),
              const WDiv(key: first, child: _Mounted()),
              const WInput(key: second, className: 'w-20'),
              const WCodeInput(
                length: 1,
                className: 'flex flex-row',
                boxClassName: 'w-4 h-4',
              ),
            ],
          ),
        );

        await tester.pumpWidget(row(const {}));
        expect(tester.takeException(), isNull, reason: classes);
        final List<State> before = [
          tester.state(find.byType(_Mounted)),
          ...tester.stateList(find.byType(EditableText)),
        ];
        expect(before, hasLength(3));

        await tester.pumpWidget(row(off));
        expect(tester.takeException(), isNull, reason: classes);
        expect(
          [
            tester.state(find.byType(_Mounted)),
            ...tester.stateList(find.byType(EditableText)),
          ],
          before,
          reason: classes,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('a flex parent reads a theme alias as the classes it stands for', () {
    const Key first = Key('first');
    const Key second = Key('second');

    /// Lays [children] out under [parent], 300 by 300, with [stands] as what
    /// the class `alias` stands for.
    Future<void> pumpAlias(
      WidgetTester tester,
      String stands,
      String parent,
      List<Widget> children,
    ) => tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(aliases: {'alias': stands}),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 300,
              child: WDiv(className: 'flex $parent', children: children),
            ),
          ),
        ),
      ),
    );

    for (final String parent in const [
      'flex-row',
      'flex-row justify-between',
    ]) {
      for (final (String name, Widget child) in const <(String, Widget)>[
        ('a WDiv', WDiv(key: first, className: 'alias h-10')),
        ('a WText', WText('a', key: first, className: 'alias')),
        ('a widget of the app', _Classed(key: first, className: 'alias h-10')),
      ]) {
        for (final String stands in const ['flex-1', 'flex-auto', 'grow']) {
          // A text that may grow keeps the width of its line.
          if (child is WText && stands == 'flex-auto') continue;
          testWidgets('$name with an alias for $stands takes the remainder, '
              '"$parent"', (tester) async {
            await pumpAlias(tester, stands, parent, [
              child,
              const WDiv(key: second, className: 'w-24 h-10'),
            ]);

            expect(tester.takeException(), isNull);
            expect(tester.getSize(find.byKey(first)).width, 204);
            expect(tester.getSize(find.byKey(second)).width, 96);
          });
        }
      }

      testWidgets('an alias for w-full takes the remainder, "$parent"', (
        tester,
      ) async {
        await pumpAlias(tester, 'w-full', parent, const [
          WDiv(key: first, className: 'alias h-10'),
          WDiv(key: second, className: 'w-24 h-10'),
        ]);

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 204);
      });

      testWidgets('an alias without a flex class changes nothing, "$parent"', (
        tester,
      ) async {
        await pumpAlias(tester, 'bg-white p-2', parent, const [
          WDiv(key: first, className: 'alias w-20 h-10'),
          WDiv(key: second, className: 'w-24 h-10'),
        ]);

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, 80);
        expect(tester.getSize(find.byKey(second)).width, 96);
      });
    }

    for (final double window in const [390, 900]) {
      testWidgets('an alias for "flex-1 md:flex-none" ends its claim at '
          '$window', (tester) async {
        useViewport(tester, window);
        await pumpAlias(
          tester,
          'flex-1 md:flex-none',
          'flex-row justify-between',
          const [
            WDiv(
              key: first,
              className: 'alias h-10',
              child: SizedBox(width: 40),
            ),
            WDiv(key: second, className: 'w-24 h-10'),
          ],
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(first)).width,
          window < 768 ? 204 : 40,
        );
      });
    }

    testWidgets('an alias for shrink-0 keeps its width in a row that shrinks', (
      tester,
    ) async {
      await pumpAlias(tester, 'shrink-0', 'flex-row justify-between', const [
        WDiv(key: first, className: 'alias w-[200px] h-10'),
        WDiv(key: second, className: 'w-[200px] h-10'),
      ]);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 200);
      expect(tester.getSize(find.byKey(second)).width, 100);
    });

    testWidgets('an alias for basis-1/2 takes half the row', (tester) async {
      await pumpAlias(tester, 'basis-1/2', 'flex-row', const [
        WDiv(key: first, className: 'alias h-10'),
      ]);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 150);
    });

    testWidgets('an alias for order-last goes last', (tester) async {
      await pumpAlias(tester, 'order-last', 'flex-row', const [
        WDiv(key: first, className: 'alias w-10 h-10'),
        WDiv(key: second, className: 'w-24 h-10'),
      ]);

      expect(tester.getTopLeft(find.byKey(second)).dx, 0);
      expect(tester.getTopLeft(find.byKey(first)).dx, 96);
    });

    testWidgets('an alias for a width is not stretched in a column', (
      tester,
    ) async {
      await pumpAlias(tester, 'w-10', 'flex-col', const [
        WDiv(key: first, className: 'alias h-10'),
        WDiv(key: second, className: 'h-10'),
      ]);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 40);
      expect(tester.getSize(find.byKey(second)).width, 300);
    });
  });

  group('a flex row judges its children as they are now', () {
    const Key first = Key('first');
    const Key second = Key('second');

    Widget row(String parent, List<Widget> children) =>
        inBox(WDiv(className: 'flex flex-row $parent', children: children));

    /// Children the row cannot ask for their flex class, each growing.
    final Map<String, Widget Function()> opaque = <String, Widget Function()>{
      'a widget of the app': () => const _Cell(key: first),
      'a Builder': () => Builder(
        key: first,
        builder: (_) => const WDiv(className: 'flex-1 h-10'),
      ),
      'a Spacer': () => const Spacer(key: first),
    };

    for (final MapEntry<String, Widget Function()> child in opaque.entries) {
      for (final double window in const [390, 900]) {
        for (final (String parent, String classes) in const [
          ('justify-between', 'flex-1 md:flex-none'),
          ('justify-between', 'flex-1 hidden'),
          ('justify-between', 'flex-1 md:hidden'),
          ('lg:justify-between', 'shrink'),
          ('lg:justify-between', 'md:flex-1'),
        ]) {
          testWidgets(
            '${child.key} beside "$classes" flexes itself at $window, $parent',
            (tester) async {
              useViewport(tester, window);
              await tester.pumpWidget(
                row(parent, [
                  child.value(),
                  WDiv(className: classes, child: const SizedBox(width: 40)),
                ]),
              );

              expect(tester.takeException(), isNull);
              expect(
                find.ancestor(
                  of: find.byKey(first),
                  matching: find.byType(Flexible),
                ),
                findsNothing,
              );
            },
          );
        }
      }
    }

    testWidgets('a widget of the app takes its share beside one that may end', (
      tester,
    ) async {
      useViewport(tester, 390);
      await tester.pumpWidget(
        row('justify-between', const [
          _Cell(key: first),
          WDiv(className: 'flex-1 md:flex-none'),
        ]),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 150);
    });

    testWidgets('an input keeps its State in a row with a widget of the app', (
      tester,
    ) async {
      Future<State> pumpAt(double window) async {
        useViewport(tester, window);
        await tester.pumpWidget(
          row('md:justify-between', const [
            Text('x'),
            WCodeInput(
              length: 1,
              className: 'flex flex-row md:flex-1',
              boxClassName: 'w-4 h-4',
            ),
          ]),
        );
        expect(tester.takeException(), isNull);

        return tester.state(find.byType(EditableText));
      }

      final State before = await pumpAt(390);
      expect(await pumpAt(900), before);
    });

    for (final (String name, Widget Function(String) box)
        in <(String, Widget Function(String))>[
          (
            'WCard',
            (String classes) => WCard(
              key: first,
              className: classes,
              child: const WText(longLabel),
            ),
          ),
          (
            'WBadge',
            (String classes) =>
                WBadge(longLabel, key: first, className: classes),
          ),
          (
            'WWheelPicker',
            (String classes) => WWheelPicker<String>(
              key: first,
              items: const [longLabel],
              value: longLabel,
              onChanged: (_) {},
              className: classes,
            ),
          ),
        ]) {
      testWidgets('$name "md:flex-1" keeps one wrapper as a share ends', (
        tester,
      ) async {
        useViewport(tester, 900);
        for (final Set<String> states in const [
          <String>{},
          {'selected'},
        ]) {
          await tester.pumpWidget(
            row('justify-between', [
              box('md:flex-1'),
              WDiv(className: 'flex-1 selected:hidden', states: states),
            ]),
          );

          expect(tester.takeException(), isNull, reason: '$states');
          expect(
            tester.getSize(find.byKey(first)).width,
            states.isEmpty ? 150 : 300,
          );
        }
      });

      testWidgets('$name "md:flex-1" sits beside a text on both sides of md', (
        tester,
      ) async {
        for (final double window in const [390, 900]) {
          for (final String parent in const [
            'justify-between',
            'overflow-hidden',
          ]) {
            useViewport(tester, window);
            await tester.pumpWidget(
              row(parent, [box('md:flex-1'), const WText(longLabel)]),
            );

            expect(tester.takeException(), isNull, reason: '$window $parent');
            expect(tester.getSize(find.byKey(first)).width, 150);
          }
        }
      });
    }

    for (final String parent in const ['justify-between', 'overflow-hidden']) {
      for (final (String name, Widget child) in <(String, Widget)>[
        ('WDiv hidden', const WDiv(className: 'flex-1 md:hidden')),
        (
          'WDiv absolute',
          const WDiv(
            className: 'flex-1 md:absolute',
            child: SizedBox(width: 20, height: 10),
          ),
        ),
        ('WText hidden', const WText('x', className: 'flex-1 md:hidden')),
        ('WDiv hidden, w-full', const WDiv(className: 'w-full flex-1 hidden')),
        (
          'WAnchor hidden',
          const WAnchor(child: WDiv(className: 'flex-1 md:hidden')),
        ),
        (
          'WCodeInput hidden',
          const WCodeInput(className: 'flex w-full flex-1 md:hidden'),
        ),
      ]) {
        testWidgets('$name leaves the room to a text, $parent', (tester) async {
          useViewport(tester, 900);
          await tester.pumpWidget(
            row(parent, [child, const WText('fifteen letters', key: second)]),
          );

          expect(tester.takeException(), isNull);
          // One line: 15 letters of the 14 px test font.
          expect(tester.getSize(find.byKey(second)).width, greaterThan(200));
        });
      }
    }

    for (final String parent in const [
      '',
      'justify-between',
      'overflow-hidden',
    ]) {
      for (final (String name, Widget child) in const <(String, Widget)>[
        ('WText', WText(longLabel, className: 'flex-1 md:absolute')),
        (
          'WCodeInput',
          WCodeInput(
            className: 'flex flex-row flex-1 md:absolute',
            boxClassName: 'flex-1 h-8',
          ),
        ),
      ]) {
        testWidgets('an absolute $name stays inside a "$parent" row', (
          tester,
        ) async {
          useViewport(tester, 900);
          for (final Widget sibling in const <Widget>[
            WDiv(className: 'w-10 h-10'),
            WDiv(className: 'w-full h-10'),
          ]) {
            await tester.pumpWidget(row(parent, [child, sibling]));

            expect(tester.takeException(), isNull, reason: '$sibling');
          }
        });
      }
    }

    for (final (String name, Widget child) in <(String, Widget)>[
      (
        'WCard',
        const WCard(className: 'flex-1 md:flex-none', child: Text('Go')),
      ),
      ('WBadge', const WBadge('Go', className: 'flex-1 md:flex-none')),
      ('an absolute WBadge', const WBadge('Go', className: 'grow md:absolute')),
      (
        'WButton',
        WButton(
          onTap: () {},
          className: 'flex-1 md:flex-none',
          child: const Text('Go'),
        ),
      ),
    ]) {
      testWidgets('$name that a class took out keeps only its own width', (
        tester,
      ) async {
        useViewport(tester, 900);
        await tester.pumpWidget(
          row('justify-between', [
            child,
            const WText('fifteen letters', key: second),
          ]),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(second)).width, greaterThan(200));
      });
    }

    testWidgets('a WInput and a WButton, which never hide, keep their flex '
        'class under hidden', (tester) async {
      useViewport(tester, 900);
      await tester.pumpWidget(
        row('justify-between', const [
          WInput(key: first, className: 'flex-1 md:hidden'),
          WDiv(className: 'w-10 h-10'),
        ]),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, 260);

      await tester.pumpWidget(
        inBox(
          WDiv(
            className: 'flex flex-col',
            children: [
              WButton(
                key: first,
                onTap: () {},
                className: 'flex-1 md:hidden',
                child: const Text('Go'),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(first)).width, lessThan(100));
    });

    testWidgets('a hidden w-full flex-1 box takes no room of a plain row', (
      tester,
    ) async {
      useViewport(tester, 900);
      await tester.pumpWidget(
        row('', const [
          WDiv(className: 'w-full flex-1 md:hidden'),
          WText('Go', key: second),
        ]),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getTopLeft(find.byKey(second)).dx, 0);
    });

    /// Types into the one field of [tree] at 390, widens to 900, and expects
    /// the text and the focus to be there still.
    Future<void> expectTyped(WidgetTester tester, Widget tree) async {
      useViewport(tester, 390);
      await tester.pumpWidget(tree);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(EditableText), '1234');
      await tester.pump();

      for (final double window in const [900, 390]) {
        useViewport(tester, window);
        await tester.pumpWidget(tree);
        expect(tester.takeException(), isNull, reason: '$window');

        final EditableTextState field = tester.state(find.byType(EditableText));
        expect(field.textEditingValue.text, '1234', reason: '$window');
        expect(field.widget.focusNode.hasFocus, isTrue, reason: '$window');
      }
    }

    for (final (String name, Widget input) in const <(String, Widget)>[
      ('a WInput', WInput(className: 'w-24')),
      ('a WInput in a div', WDiv(className: 'w-24', child: WInput())),
    ]) {
      testWidgets('$name keeps its text beside "flex-auto md:shrink-0"', (
        tester,
      ) async {
        await expectTyped(
          tester,
          row('justify-between', [
            const WDiv(className: 'flex-auto md:shrink-0', child: WText('x')),
            input,
          ]),
        );
      });
    }

    for (final (String parent, List<Widget> children)
        in const <(String, List<Widget>)>[
          (
            'items-center justify-between',
            [
              WDiv(className: 'md:flex-1'),
              WDiv(className: 'w-24', child: WInput()),
              WDiv(className: 'md:flex-1'),
            ],
          ),
          (
            'items-center justify-between gap-2',
            [
              WText('Logo', className: 'md:flex-1'),
              WDiv(className: 'w-24', child: WInput()),
              WText('End', className: 'md:flex-1 text-right'),
            ],
          ),
          (
            'justify-between',
            [
              WDiv(className: 'flex-1 md:grow-0'),
              WInput(className: 'w-24'),
              WDiv(className: 'md:flex-1'),
            ],
          ),
          (
            'overflow-hidden',
            [
              WDiv(className: 'md:flex-1'),
              WDiv(className: 'w-24', child: WInput()),
              WDiv(className: 'md:flex-1'),
            ],
          ),
          (
            'flex-col h-full',
            [
              WDiv(className: 'md:flex-1'),
              WDiv(child: WInput()),
              WDiv(className: 'md:flex-1'),
            ],
          ),
          (
            'flex-col h-full',
            [
              WDiv(className: 'hidden md:flex flex-1'),
              WDiv(child: WInput()),
              WDiv(className: 'flex-1 md:hidden'),
            ],
          ),
          (
            'flex-col md:items-center h-full',
            [
              WDiv(className: 'p-2', child: WText('title')),
              WInput(className: 'w-64'),
              WDiv(className: 'flex-1 md:flex-none'),
            ],
          ),
          (
            'flex-col md:items-start h-full',
            [
              WDiv(className: 'p-2', child: WText('title')),
              WInput(className: 'w-64'),
              WButton(className: 'flex-1 md:flex-none', child: WText('go')),
            ],
          ),
          (
            'flex-col md:items-center h-full',
            [
              WDiv(className: 'md:flex-1'),
              WInput(className: 'w-64'),
              WDiv(className: 'md:flex-1'),
            ],
          ),
          (
            'flex-col md:items-center h-full',
            [
              WDiv(className: 'p-2', child: WText('title')),
              WInput(className: 'w-64'),
              WButton(className: 'flex-1', child: WText('go')),
            ],
          ),
          (
            'flex-col md:items-center h-full',
            [
              WText('title'),
              WButton(
                className: 'md:flex-1',
                child: WInput(className: 'w-64'),
              ),
            ],
          ),
          (
            'flex-col md:items-center overflow-y-auto',
            [
              WDiv(className: 'flex-1 md:hidden'),
              WDiv(child: WInput(className: 'w-64')),
              WDiv(className: 'flex-1 md:hidden'),
            ],
          ),
          (
            'flex-col items-center md:items-stretch h-full',
            [
              WDiv(className: 'p-2', child: WText('title')),
              WInput(className: 'w-64'),
              WDiv(className: 'flex-1 md:flex-none'),
            ],
          ),
          (
            'flex-col h-full',
            [
              WAnchor(child: WText('a', className: 'max-w-xs md:flex-1')),
              WInput(className: 'w-64'),
              WAnchor(child: WText('b', className: 'max-w-xs md:flex-1')),
            ],
          ),
          (
            '',
            [
              WDiv(className: 'w-full md:hidden'),
              WInput(className: 'w-24'),
              WDiv(className: 'hidden md:flex w-full'),
            ],
          ),
          (
            'justify-between',
            [
              WDiv(className: 'w-full md:hidden'),
              WInput(className: 'w-24'),
              WDiv(className: 'hidden md:flex w-full'),
            ],
          ),
          (
            'justify-between',
            [
              WDiv(className: 'hidden md:flex flex-1'),
              WDiv(className: 'w-24', child: WInput()),
            ],
          ),
          (
            'justify-between',
            [
              WDiv(className: 'hidden md:flex-wrap flex-1'),
              WDiv(className: 'w-24', child: WInput()),
            ],
          ),
          (
            'justify-between',
            [
              WDiv(className: 'absolute md:relative flex-1'),
              WDiv(className: 'w-24', child: WInput()),
            ],
          ),
        ]) {
      testWidgets('a field between ${children.first} and ${children.last} '
          'keeps its text, $parent', (tester) async {
        await expectTyped(tester, row(parent, children));
      });
    }

    testWidgets('a field keeps its State while selected:flex-1 moves from one '
        'side of it to the other', (tester) async {
      Widget tabs({required bool firstIsSelected}) => row('justify-between', [
        WDiv(
          className: 'selected:flex-1',
          states: {if (firstIsSelected) 'selected'},
        ),
        const WDiv(className: 'w-24', child: WInput()),
        WDiv(
          className: 'selected:flex-1',
          states: {if (!firstIsSelected) 'selected'},
        ),
      ]);

      await tester.pumpWidget(tabs(firstIsSelected: true));
      final State before = tester.state(find.byType(EditableText));

      for (final bool firstIsSelected in const [false, true]) {
        await tester.pumpWidget(tabs(firstIsSelected: firstIsSelected));

        expect(tester.takeException(), isNull);
        expect(tester.state(find.byType(EditableText)), same(before));
      }
    });

    for (final (String parent, String share) in const [
      ('', 'flex-1'),
      ('flex-col', 'flex-1'),
      ('', 'w-full'),
      ('justify-between', 'w-full'),
    ]) {
      testWidgets(
        'a pane of $share keeps its field when it swaps to a class that '
        'hides it below md, parent "$parent"',
        (tester) async {
          Widget page({required bool isOpen}) => row(parent, [
            const WDiv(className: 'w-20', child: WText('list')),
            WDiv(
              className: isOpen
                  ? 'flex flex-col $share'
                  : 'hidden md:flex flex-col $share',
              child: const WInput(),
            ),
          ]);

          await tester.pumpWidget(page(isOpen: true));
          await tester.enterText(find.byType(EditableText), 'ab');
          final State before = tester.state(find.byType(EditableText));

          for (final bool isOpen in const [false, true]) {
            await tester.pumpWidget(page(isOpen: isOpen));

            expect(tester.takeException(), isNull);
            expect(tester.state(find.byType(EditableText)), same(before));
          }
        },
      );
    }

    for (final (String parent, double width, String name, List<Widget> swap)
        in [
          for (final String parent in const ['', 'flex-col']) ...[
            (
              parent,
              900.0,
              'a card',
              const [
                WCard(className: 'flex flex-col flex-1', child: WInput()),
                WCard(
                  className: 'hidden md:flex flex-col flex-1',
                  child: WInput(),
                ),
              ],
            ),
            for (final double width in const [390, 900]) ...[
              (
                parent,
                width,
                'an input that may hide',
                const [
                  WInput(className: 'flex-1'),
                  WInput(className: 'flex-1 md:hidden'),
                ],
              ),
              (
                parent,
                width,
                'an input that widens',
                const [
                  WInput(className: 'w-64'),
                  WInput(className: 'w-64 md:flex-1'),
                ],
              ),
            ],
          ],
          for (final double width in const [390, 900])
            (
              'flex-col',
              width,
              'a button',
              const [
                WButton(className: 'flex-1', child: WInput()),
                WButton(className: 'flex-1 md:hidden', child: WInput()),
              ],
            ),
          for (final String parent in const [
            'flex-col',
            'flex-col md:flex-row',
          ])
            for (final String closed in const ['w-full md:w-80', 'w-full'])
              (
                parent,
                390.0,
                'a box of "$closed"',
                [
                  WDiv(className: closed, child: const WInput()),
                  const WDiv(className: 'w-full md:flex-1', child: WInput()),
                ],
              ),
        ]) {
      testWidgets('$name keeps its field when its own class changes, '
          'parent "$parent" at $width', (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(row(parent, [swap.first]));
        await tester.enterText(find.byType(EditableText), 'ab');
        final State before = tester.state(find.byType(EditableText));

        // There and back: a hidden half has no field on screen to compare.
        for (final Widget child in swap.reversed) {
          await tester.pumpWidget(row(parent, [child]));

          expect(tester.takeException(), isNull);
        }
        expect(tester.state(find.byType(EditableText)), same(before));
      });
    }

    for (final String parent in const ['justify-between', 'flex-col']) {
      testWidgets('a box keeps its field when an equal one before it goes, '
          'parent "$parent"', (tester) async {
        Widget form({required bool isShown}) => row(parent, [
          if (isShown) const WDiv(className: 'md:flex-1', child: WInput()),
          const WDiv(className: 'w-24', child: WText('or')),
          const WDiv(className: 'md:flex-1', child: WInput()),
        ]);

        await tester.pumpWidget(form(isShown: true));
        await tester.enterText(find.byType(EditableText).last, 'kept');
        await tester.pumpWidget(form(isShown: false));

        expect(tester.takeException(), isNull);
        expect(
          tester
              .state<EditableTextState>(find.byType(EditableText))
              .textEditingValue
              .text,
          'kept',
        );
      });
    }

    for (final String parent in const ['', 'justify-between', 'flex-col']) {
      for (final (String name, Widget Function(String) field) in [
        ('a WInput', (classes) => WInput(className: classes)),
        ('a keyed WInput', (classes) => WInput(key: first, className: classes)),
        (
          'a WDiv around a field',
          (classes) => WDiv(className: classes, child: const WInput()),
        ),
      ]) {
        testWidgets('$name keeps its text when its className gains a dark: '
            'class, parent "$parent"', (tester) async {
          await tester.pumpWidget(row(parent, [field('flex-1 bg-white')]));
          await tester.enterText(find.byType(EditableText), 'ab');
          final State before = tester.state(find.byType(EditableText));

          for (final String classes in const [
            'flex-1 bg-white dark:bg-black',
            'flex-1 bg-white',
          ]) {
            await tester.pumpWidget(row(parent, [field(classes)]));

            expect(tester.takeException(), isNull);
            expect(tester.state(find.byType(EditableText)), same(before));
          }
        });
      }
    }

    for (final String parent in const ['', 'justify-between', 'flex-col']) {
      for (final (String name, Widget sibling) in <(String, Widget)>[
        ('WBadge', const WBadge('new', className: 'md:flex-1')),
        (
          'WCheckbox',
          WCheckbox(value: true, onChanged: (_) {}, className: 'md:flex-1'),
        ),
        (
          'WRadio',
          WRadio<int>(
            value: 1,
            groupValue: 1,
            onChanged: (_) {},
            className: 'md:flex-1',
          ),
        ),
        (
          'WSwitch',
          WSwitch(value: true, onChanged: (_) {}, className: 'md:flex-1'),
        ),
        ('WIcon', const WIcon(Icons.close, className: 'md:flex-1')),
        ('a widget of the app', const _Classed(className: 'md:flex-1')),
      ]) {
        // A row that shrinks its children wraps a widget it cannot ask, and one
        // that flexes itself throws there.
        if (sibling is _Classed && parent == 'justify-between') continue;

        testWidgets('a WCard keeps its field when $name before it goes, '
            'parent "$parent"', (tester) async {
          const Widget card = WCard(className: 'md:flex-1', child: WInput());

          await tester.pumpWidget(row(parent, [sibling, card]));
          await tester.enterText(find.byType(EditableText), 'ab');
          final State state = tester.state(find.byType(EditableText));
          await tester.pumpWidget(row(parent, [card]));

          expect(tester.takeException(), isNull);
          expect(tester.state(find.byType(EditableText)), same(state));
        });
      }
    }

    const Widget boxedField = WDiv(className: 'w-24', child: WInput());
    const Widget bareField = WInput(className: 'flex-1');
    const Widget button = WButton(child: WText('go'));

    // What a sibling or a class does to a field in a row that no prefix
    // changes: the same as without any wrapper.
    for (final (
          String name,
          List<String> parents,
          List<Widget> before,
          List<Widget> after,
        )
        in const <(String, List<String>, List<Widget>, List<Widget>)>[
          (
            'a text arrives between a flex-1 box and its box',
            ['', 'justify-between'],
            [WDiv(className: 'flex-1'), boxedField],
            [WDiv(className: 'flex-1'), WText('t'), boxedField],
          ),
          (
            'a text arrives beside a w-full title',
            ['', 'justify-between'],
            [WText('title', className: 'w-full'), boxedField],
            [WText('title', className: 'w-full'), WText('t'), boxedField],
          ),
          (
            'a text arrives beside an Expanded',
            ['', 'justify-between'],
            [Expanded(child: SizedBox()), boxedField],
            [Expanded(child: SizedBox()), WText('t'), boxedField],
          ),
          (
            'its box gains shrink-0',
            ['', 'justify-between'],
            [WDiv(className: 'flex-1'), boxedField],
            [
              WDiv(className: 'flex-1'),
              WDiv(className: 'w-24 shrink-0', child: WInput()),
            ],
          ),
          (
            'a flex-1 text arrives before it',
            ['', 'justify-between', 'flex-col'],
            [bareField, button],
            [WText('Error', className: 'flex-1'), bareField, button],
          ),
          (
            'its flex-1 becomes a width',
            ['', 'flex-col'],
            [bareField, button],
            [WInput(className: 'w-24'), button],
          ),
          (
            'the boxes on both sides lose their flex-1',
            ['', 'flex-col'],
            [
              WDiv(className: 'flex-1'),
              WInput(className: 'w-24'),
              WDiv(className: 'flex-1'),
            ],
            [
              WDiv(className: 'w-4'),
              WInput(className: 'w-24'),
              WDiv(className: 'w-4'),
            ],
          ),
        ]) {
      for (final String parent in parents) {
        testWidgets('a field keeps its State when $name, parent "$parent"', (
          tester,
        ) async {
          await tester.pumpWidget(row(parent, before));
          await tester.enterText(find.byType(EditableText), 'ab');
          final State state = tester.state(find.byType(EditableText));

          for (final List<Widget> children in [after, before]) {
            await tester.pumpWidget(row(parent, children));

            expect(tester.takeException(), isNull);
            expect(tester.state(find.byType(EditableText)), same(state));
          }
        });
      }
    }

    for (final double window in const [390, 900]) {
      for (final (String name, Widget late) in const <(String, Widget)>[
        ('WIcon', WIcon(Icons.close, className: 'text-lg')),
        ('widget of the app', _Cell()),
      ]) {
        for (final String parent in const [
          'justify-between',
          'md:justify-between',
        ]) {
          testWidgets('a $name that comes and goes leaves the field beside it '
              'alone at $window, $parent', (tester) async {
            useViewport(tester, window);
            Widget search({required bool isTyped}) => row(parent, [
              const WDiv(
                className: 'flex-1 md:flex-none',
                child: WText('Orders'),
              ),
              const WDiv(className: 'w-24', child: WInput()),
              if (isTyped) late,
            ]);

            await tester.pumpWidget(search(isTyped: false));
            await tester.enterText(find.byType(EditableText), 'ab');
            final EditableTextState before = tester.state(
              find.byType(EditableText),
            );

            for (final bool isTyped in const [true, false]) {
              await tester.pumpWidget(search(isTyped: isTyped));

              expect(tester.takeException(), isNull);
              expect(tester.state(find.byType(EditableText)), same(before));
              expect(before.textEditingValue.text, 'ab');
              expect(before.widget.focusNode.hasFocus, isTrue);
            }
          });
        }
      }
    }

    // The shapes of #470: a sibling or a class comes and goes, and no child
    // that stays is mounted again.
    Future<void> expectKept(
      WidgetTester tester,
      Widget before,
      Widget after,
    ) async {
      List<State> states() => [
        ...tester.stateList(find.byType(_Mounted)),
        ...tester.stateList(find.byType(EditableText)),
      ];

      await tester.pumpWidget(before);
      final List<State> first = states();
      expect(first, isNotEmpty);

      for (final Widget tree in [after, before]) {
        await tester.pumpWidget(tree);

        expect(tester.takeException(), isNull);
        // Every one of the first that the tree still has room for is the same
        // object: a remount would put a new State in its place.
        final List<State> now = states();
        expect(now, everyElement(isIn(first)));
        expect(now, hasLength(first.length));
      }
    }

    Widget rightToLeft(Widget child) =>
        Directionality(textDirection: TextDirection.rtl, child: child);

    for (final double window in const [390, 900]) {
      testWidgets('a field keeps its State when the last child goes from a '
          'right to left justify-between row at $window (#470)', (
        tester,
      ) async {
        useViewport(tester, window);
        const Widget last = WBadge(
          'b',
          className: 'flex-1 md:absolute order-first',
        );
        const Key probes = Key('probes');
        Widget tree({required bool hasLast}) => row('justify-between', [
          rightToLeft(
            WDiv(
              key: probes,
              className: 'flex justify-between',
              children: [
                const WCard(className: 'flex-1', child: WInput()),
                const WDiv(
                  className: 'flex flex-col md:flex-1 w-20',
                  child: WInput(),
                ),
                const Padding(padding: EdgeInsets.all(1), child: _Mounted()),
                if (hasLast) last,
              ],
            ),
          ),
        ]);

        await expectKept(tester, tree(hasLast: true), tree(hasLast: false));
      });

      testWidgets('a field keeps its State when the last child goes from a '
          'right to left justify-around row at $window (#470)', (tester) async {
        useViewport(tester, window);
        Widget tree({required bool hasLast}) => rightToLeft(
          row('justify-around', [
            const WSpacer(className: 'w-full h-2'),
            const WDiv(
              className: 'max-w-xs',
              child: WInput(className: 'w-20'),
            ),
            if (hasLast)
              const WCard(className: 'flex-1 md:absolute', child: SizedBox()),
          ]),
        );

        await expectKept(tester, tree(hasLast: true), tree(hasLast: false));
      });

      testWidgets('a child keeps its State when the last one goes from an '
          'items-center row at $window (#470)', (tester) async {
        useViewport(tester, window);
        Widget tree({required bool hasLast}) =>
            row('items-center justify-between gap-2', [
              const WAnchor(
                child: WDiv(className: 'md:hidden truncate', child: _Mounted()),
              ),
              const WButton(className: 'px-2 shrink-0', child: _Mounted()),
              const WSpacer(className: 'w-full h-2'),
              if (hasLast) const WText('x', className: 'w-full md:w-32'),
            ]);

        await expectKept(tester, tree(hasLast: true), tree(hasLast: false));
      });
    }

    testWidgets('a field keeps its State when a text arrives before it beside '
        'a claim a prefix can end (#470)', (tester) async {
      useViewport(tester, 900);
      Widget tree({required bool hasText}) => row('justify-between', [
        if (hasText) const WText('t'),
        const WDiv(className: 'w-24', child: WInput()),
        const WDiv(className: 'flex-1 md:hidden'),
      ]);

      await expectKept(tester, tree(hasText: false), tree(hasText: true));
    });

    for (final String parent in const ['justify-between', 'overflow-hidden']) {
      testWidgets('a field keeps its State when the pane beside it changes its '
          'class in a "$parent" row (#470)', (tester) async {
        useViewport(tester, 900);
        Widget tree({required bool isOpen}) => row(parent, [
          const WDiv(className: 'w-24', child: WInput()),
          WDiv(className: isOpen ? 'flex-1' : 'hidden md:flex flex-1'),
        ]);

        await expectKept(tester, tree(isOpen: true), tree(isOpen: false));
      });
    }

    testWidgets('a field keeps its State at md between two boxes that cancel '
        'their share and hide (#470)', (tester) async {
      final Widget tree = row('flex-col', const [
        WDiv(className: 'flex-1 grow-0 md:hidden'),
        WInput(),
        WDiv(className: 'flex-1 grow-0 md:hidden'),
      ]);
      useViewport(tester, 390);
      await tester.pumpWidget(tree);
      final State field = tester.state(find.byType(EditableText));

      for (final double window in const [900, 390]) {
        useViewport(tester, window);
        await tester.pumpWidget(tree);

        expect(tester.takeException(), isNull, reason: '$window');
        expect(tester.state(find.byType(EditableText)), same(field));
      }
    });

    const List<SelectOption<int>> options = [
      SelectOption(value: 1, label: 'One'),
    ];
    for (final (String name, Widget child) in <(String, Widget)>[
      ('WIcon', const WIcon(Icons.close)),
      (
        'WImage',
        WImage(
          src: 'asset://x.png',
          className: 'w-10 h-10',
          errorBuilder: (_, _, _) => const SizedBox(),
        ),
      ),
      (
        'WSvg',
        const WSvg.string(
          '<svg viewBox="0 0 4 4"></svg>',
          className: 'w-5 h-5',
        ),
      ),
      ('WSpacer', const WSpacer(className: 'w-4')),
      (
        'WTabs',
        WTabs(
          tabs: const ['A'],
          selectedIndex: 0,
          panelBuilder: (_) => const SizedBox(),
        ),
      ),
      ('WTooltip', const WTooltip(message: 'm', child: WText('x'))),
      (
        'WPopover',
        WPopover(
          triggerBuilder: (_, _, _) => const WText('x'),
          contentBuilder: (_, _) => const SizedBox(),
        ),
      ),
      ('WSelect', const WSelect<int>(options: options, placeholder: 'x')),
      ('WDatePicker', const WDatePicker(placeholder: 'x')),
      ('WFormSelect', WFormSelect<int>(options: options, placeholder: 'x')),
      (
        'WFormMultiSelect',
        WFormMultiSelect<int>(options: options, placeholder: 'x'),
      ),
      ('WFormDatePicker', WFormDatePicker(placeholder: 'x')),
      ('a bare WFormInput', WFormInput()),
      ('a labelled WFormInput', WFormInput(label: 'x')),
      ('a bare WFormCheckbox', WFormCheckbox()),
      ('a labelled WFormCheckbox', WFormCheckbox(labelText: 'x')),
      (
        'WWheelPicker',
        WWheelPicker<String>(items: const ['x'], value: 'x', onChanged: (_) {}),
      ),
    ]) {
      testWidgets('a text shrinks beside $name once a share has ended', (
        tester,
      ) async {
        useViewport(tester, 900);
        await tester.pumpWidget(
          row('justify-between', [
            const WDiv(className: 'flex-1 md:hidden'),
            const WText(longLabel),
            child,
          ]),
        );

        expect(tester.takeException(), isNull);
      });
    }

    for (final (String name, Widget child) in const <(String, Widget)>[
      ('WIcon', WIcon(Icons.close, className: 'text-lg')),
      (
        'WSvg',
        WSvg.string(
          '<svg viewBox="0 0 4 4"></svg>',
          className: 'w-[18px] h-[18px]',
        ),
      ),
      ('WSpacer', WSpacer(className: 'w-[18px]')),
    ]) {
      testWidgets('a $name takes no share from a text once one has ended', (
        tester,
      ) async {
        useViewport(tester, 900);
        for (final (String text, Matcher width) in <(String, Matcher)>[
          ('fifteen letters', greaterThan(200)),
          (longLabel, equals(282)),
        ]) {
          await tester.pumpWidget(
            row('justify-between', [
              const WDiv(className: 'flex-1 md:hidden'),
              WText(text, key: second),
              child,
            ]),
          );

          expect(tester.takeException(), isNull, reason: text);
          expect(tester.getSize(find.byKey(second)).width, width, reason: text);
        }
      });
    }

    for (final String parent in const [
      '',
      'justify-between',
      'md:justify-between',
    ]) {
      for (final String classes in const [
        'w-full md:flex-1',
        'w-full flex-1 md:flex-none',
        'w-full md:flex-1 md:w-40',
        'w-full flex-1 md:flex-none md:w-40',
      ]) {
        testWidgets('a WCodeInput "$classes" keeps its code in a "$parent" '
            'row', (tester) async {
          await expectTyped(
            tester,
            row(parent, [
              WCodeInput(
                key: first,
                length: 4,
                className: 'flex flex-row $classes',
                boxClassName: 'flex-1 h-8',
              ),
              const SizedBox(width: 60, height: 10),
            ]),
          );

          expect(tester.getSize(find.byKey(first)).width, 240);
        });
      }
    }

    for (final String classes in const [
      'flex-1 md:grow-0',
      'flex-1 md:flex-none',
      'absolute flex-1',
    ]) {
      testWidgets('md:justify-start mounts nothing beside "$classes"', (
        tester,
      ) async {
        await expectTyped(
          tester,
          row('justify-between md:justify-start', [
            WDiv(className: classes, child: const WText('x')),
            const WDiv(className: 'w-24', child: WInput()),
          ]),
        );
      });
    }

    for (final String classes in const [
      'md:flex-1',
      'flex-1 md:grow-0',
      'flex-auto md:shrink-0',
    ]) {
      testWidgets('a "$classes" div keeps its child in a scrolling column', (
        tester,
      ) async {
        await expectTyped(
          tester,
          inBox(
            WDiv(
              className: 'flex flex-col overflow-y-auto',
              children: [
                WDiv(
                  className: classes,
                  child: const SizedBox(width: 90, child: WInput()),
                ),
              ],
            ),
          ),
        );
      });
    }

    for (final String parent in const ['', 'items-center']) {
      testWidgets('a WCodeInput that turns absolute keeps its field in a '
          '"$parent" column', (tester) async {
        final Widget tree = inBox(
          WDiv(
            className: 'flex flex-col $parent',
            children: const [
              WCodeInput(
                length: 4,
                className: 'flex flex-row flex-1 md:absolute',
                boxClassName: 'w-8 h-8',
              ),
            ],
          ),
        );
        useViewport(tester, 390);
        await tester.pumpWidget(tree);
        final State field = tester.state(find.byType(EditableText));

        for (final double window in const [900, 390]) {
          useViewport(tester, window);
          await tester.pumpWidget(tree);
          expect(tester.takeException(), isNull, reason: '$window');
          expect(
            tester.state(find.byType(EditableText)),
            same(field),
            reason: '$window',
          );
        }
      });
    }

    testWidgets('a column asks a plain div for no anchor states', (
      tester,
    ) async {
      _CountingDiv.asked = 0;
      await tester.pumpWidget(
        inBox(
          const WDiv(
            className: 'flex flex-col',
            children: [_CountingDiv(className: 'p-1')],
          ),
        ),
      );

      expect(_CountingDiv.asked, 0);
    });
  });

  group('a flex child that draws its own anchor under another', () {
    const Key first = Key('first');

    testWidgets('a lifted tv:focus: box keeps its share and its place', (
      tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        inBox(
          WAnchor(
            states: const {'live'},
            child: WDiv(
              className: 'relative flex flex-row h-20',
              children: [
                WDiv(
                  key: first,
                  className: 'flex-1 self-center z-10 h-10 tv:focus:ring-2',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                  ),
                ),
                const WDiv(className: 'w-25 h-10'),
                WDiv(
                  className: 'absolute inset-0',
                  child: GestureDetector(behavior: HitTestBehavior.opaque),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);

      final Rect box = tester.getRect(find.byKey(first));
      expect(box.width, 200);

      // Above the later sibling that covers it only through its `z-10`.
      await tester.tapAt(box.center);
      expect(taps, 1);
    });

    for (final (Set<String> states, double width) in <(Set<String>, double)>[
      ({'selected'}, 300),
      ({'other'}, 40),
    ]) {
      testWidgets('a tv:focus: box follows the inherited $states', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WAnchor(
              states: states,
              child: const WDiv(
                className: 'flex flex-row overflow-hidden',
                children: [
                  WDiv(
                    key: first,
                    className:
                        'w-10 h-10 self-center selected:flex-1 tv:focus:ring-2',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, width);
      });
    }

    for (final (bool isDisabled, double width) in const [
      (true, 300.0),
      (false, 40.0),
    ]) {
      testWidgets('disabled:flex-1 follows an anchor, disabled: $isDisabled', (
        tester,
      ) async {
        await tester.pumpWidget(
          inBox(
            WAnchor(
              isDisabled: isDisabled,
              child: const WDiv(
                className: 'flex flex-row overflow-hidden',
                children: [
                  WDiv(
                    key: first,
                    className: 'w-10 h-10 disabled:flex-1 hover:bg-blue-500',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(first)).width, width);
      });
    }
  });

  group('grow / grow-0', () {
    testWidgets('grow makes a Row child expand to fill (flex: 1)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(className: 'grow h-10 bg-red-500', child: SizedBox()),
                WDiv(className: 'w-16 h-10 bg-blue-500', child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // grow -> Expanded(flex: 1): takes the remaining 300 - 64 = 236px.
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 236);
      expect(find.byType(Expanded), findsOneWidget);
    });

    testWidgets('grow-0 child keeps intrinsic width (no Expanded)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 300,
            child: WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  className: 'grow-0 w-16 h-10 bg-red-500',
                  child: SizedBox(),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Expanded), findsNothing);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 64);
    });
  });

  group('basis-*', () {
    testWidgets('basis-1/2 in a row sets child main-size to half', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 400,
            child: WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(className: 'basis-1/2 h-10 bg-red-500', child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // basis-1/2 -> half of the 400px main axis.
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 200);
    });

    testWidgets('basis-[120px] in a row sets a fixed main-size', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 400,
            child: WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  className: 'basis-[120px] h-10 bg-red-500',
                  child: SizedBox(),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).width, 120);
    });

    testWidgets('basis-1/2 in a column sets child main-size (height) to half', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            height: 400,
            child: WDiv(
              className: 'flex flex-col',
              children: [
                WDiv(className: 'basis-1/2 w-10 bg-red-500', child: SizedBox()),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(WDiv).at(1)).height, 200);
    });
  });

  group('flex-none (CSS flex: 0 0 auto)', () {
    testWidgets('flex-none child in a justify-between Row does NOT shrink', (
      tester,
    ) async {
      const fixedText = 'Subscribe';

      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            width: 400,
            child: WDiv(
              className: 'flex flex-row justify-between',
              children: [
                WDiv(className: 'flex-1', child: WText('Title that grows')),
                WDiv(className: 'flex-none px-2', child: WText(fixedText)),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      // flex-none takes no share: at most a zero flex, which lays it out as
      // if bare.
      final row = tester.widget<Row>(find.byType(Row).first);
      final flexibleCount = row.children
          .where(
            (child) =>
                child is Flexible && child is! Expanded && child.flex > 0,
          )
          .length;
      expect(
        flexibleCount,
        0,
        reason: 'flex-none child must not be wrapped with Flexible',
      );

      // It must keep its intrinsic width (not the 200px equal-flex split).
      final badgeWidth = tester.getSize(find.text(fixedText)).width;
      expect(badgeWidth, greaterThan(0));
      expect(badgeWidth, isNot(equals(200.0)));
      expect(badgeWidth, lessThan(400));
    });

    testWidgets('standalone flex-none WDiv builds with no Flexible self-wrap', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'flex-none w-16 h-16 bg-gray-200',
            child: SizedBox(),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Flexible), findsNothing);
    });
  });
}
