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

      // flex-none must not be wrapped in Flexible (which would let it shrink).
      final row = tester.widget<Row>(find.byType(Row).first);
      final flexibleCount = row.children
          .where((child) => child is Flexible && child is! Expanded)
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
