import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// A top region holding one anchor, and below it a region around a 300 px
/// wide horizontal row of 100 px anchors keyed `item1`, `item2` and so on.
///
/// [nodes] hands the row's anchors caller-owned nodes, and each anchor then
/// focuses its node on tap, the way a pointer app moves focus.
Widget harness({
  List<FocusNode>? nodes,
  int count = 5,
  Key? rowKey,
  String? restoreId,
  bool reveal = true,
  double focusScale = 1.0,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(focusScale: focusScale),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WFocusRegion(
                child: WAnchor(
                  key: const ValueKey<String>('top'),
                  onTap: () {},
                  child: const SizedBox(width: 100, height: 50),
                ),
              ),
              const SizedBox(height: 20),
              WFocusRegion(
                key: rowKey,
                restoreId: restoreId,
                reveal: reveal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 300,
                      height: 50,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (int i = 1; i <= count; i++)
                            WAnchor(
                              key: ValueKey<String>('item$i'),
                              focusNode: nodes?[i - 1],
                              onTap: nodes == null
                                  ? () {}
                                  : nodes[i - 1].requestFocus,
                              child: const SizedBox(width: 100, height: 50),
                            ),
                        ],
                      ),
                    ),
                    // A part of the region that takes a click and no focus.
                    const ColoredBox(
                      key: ValueKey<String>('blank'),
                      color: Color(0x00000000),
                      child: SizedBox(width: 40, height: 50),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A menu region of two 80 px anchors (`menu1` focuses [menuNode] on tap)
/// beside a body region holding two row regions, `a1` to `a5` above `b1` to
/// `b5`: the nesting a screen with a side menu builds.
Widget nestedHarness(FocusNode menuNode) {
  Widget row(String prefix) {
    return WFocusRegion(
      child: SizedBox(
        width: 300,
        height: 50,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (int i = 1; i <= 5; i++)
              WAnchor(
                key: ValueKey<String>('$prefix$i'),
                onTap: () {},
                child: const SizedBox(width: 100, height: 50),
              ),
          ],
        ),
      ),
    );
  }

  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WFocusRegion(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WAnchor(
                      key: const ValueKey<String>('menu1'),
                      focusNode: menuNode,
                      onTap: menuNode.requestFocus,
                      child: const SizedBox(width: 80, height: 50),
                    ),
                    WAnchor(
                      key: const ValueKey<String>('menu2'),
                      onTap: () {},
                      child: const SizedBox(width: 80, height: 50),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              WFocusRegion(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [row('a'), const SizedBox(height: 20), row('b')],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The key of the anchor holding primary focus, or null when none does.
String? focusedKey() {
  final BuildContext? context = FocusManager.instance.primaryFocus?.context;
  final Key? key = context?.findAncestorWidgetOfExactType<WAnchor>()?.key;

  return key is ValueKey<String> ? key.value : null;
}

/// Caller-owned nodes for the row, disposed when the test ends.
List<FocusNode> ownedNodes(int count) {
  return [for (int i = 1; i <= count; i++) FocusNode(debugLabel: 'item$i')];
}

Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Tab onto the top anchor, Down into the row and Right to `item4`.
Future<void> focusFourthItem(WidgetTester tester) async {
  await press(tester, LogicalKeyboardKey.tab);
  expect(focusedKey(), 'top');
  await press(tester, LogicalKeyboardKey.arrowDown);
  expect(focusedKey(), 'item1');
  for (int i = 0; i < 3; i++) {
    await press(tester, LogicalKeyboardKey.arrowRight);
  }
  expect(focusedKey(), 'item4');
}

/// A mouse click, which leaves the highlight mode as it was.
Future<void> mouseClick(WidgetTester tester, Finder finder) async {
  final TestGesture gesture = await tester.createGesture(
    kind: PointerDeviceKind.mouse,
  );
  addTearDown(gesture.removePointer);
  await gesture.down(tester.getCenter(finder));
  await gesture.up();
  await tester.pumpAndSettle();
}

double rowOffset(WidgetTester tester) {
  return tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;
}

void main() {
  setUp(WindParser.clearCache);

  group('WFocusRegion', () {
    group('Memory', () {
      testWidgets('returns keyboard re-entry to the remembered item', (
        tester,
      ) async {
        await tester.pumpWidget(harness());
        await focusFourthItem(tester);

        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        // Geometrically the item under `top` is item2; memory wins.
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'item4');
      });

      testWidgets('leaves programmatic focus where the code asked', (
        tester,
      ) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');
        expect(
          FocusManager.instance.highlightMode,
          FocusHighlightMode.traditional,
        );

        nodes[1].requestFocus();
        await tester.pumpAndSettle();

        expect(focusedKey(), 'item2');
      });

      testWidgets('restores the remembered item on an arrow key after the '
          'same exit', (tester) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item4');
      });

      testWidgets('leaves a mouse click where it lands after a key that moved '
          'no focus', (tester) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await press(tester, LogicalKeyboardKey.shiftLeft);
        await mouseClick(tester, find.byKey(const ValueKey('item2')));

        expect(focusedKey(), 'item2');
      });

      testWidgets('leaves a mouse click on another item where it lands', (
        tester,
      ) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(
          FocusManager.instance.highlightMode,
          FocusHighlightMode.traditional,
        );

        await mouseClick(tester, find.byKey(const ValueKey('item2')));

        expect(focusedKey(), 'item2');
      });

      testWidgets('leaves a touch on another item where it lands', (
        tester,
      ) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.tap(find.byKey(const ValueKey('item2')));
        await tester.pumpAndSettle();

        expect(focusedKey(), 'item2');
      });

      testWidgets('still restores on the next key after a click that focused '
          'nothing', (tester) async {
        await tester.pumpWidget(harness());
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await mouseClick(tester, find.byKey(const ValueKey('blank')));
        expect(focusedKey(), 'top');

        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'item4');
      });

      testWidgets('keeps the remembered index for a new State with the same '
          'restoreId', (tester) async {
        await tester.pumpWidget(harness(restoreId: 'home/row'));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        // A new key rebuilds the region and its anchors from scratch, so the
        // remembered node is disposed and only the stored index is left.
        await tester.pumpWidget(
          harness(restoreId: 'home/row', rowKey: const ValueKey('second')),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item4');
      });

      testWidgets('lets traversal choose for a new State with another '
          'restoreId', (tester) async {
        await tester.pumpWidget(harness(restoreId: 'home/row'));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(
          harness(restoreId: 'home/other', rowKey: const ValueKey('second')),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);

        // The new row starts unscrolled, so traversal's own pick is item1.
        expect(focusedKey(), 'item1');
      });

      testWidgets('drops its memory when the same State takes a new '
          'restoreId', (tester) async {
        await tester.pumpWidget(harness(restoreId: 'home/row'));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(harness(restoreId: 'home/other'));
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item2');
      });

      testWidgets('falls back to the index when the remembered node is '
          'disposed under the same State', (tester) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        // Same region State, but every anchor now owns a fresh node.
        await tester.pumpWidget(harness());
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item4');
      });
    });

    group('Nesting', () {
      /// Menu, then `a1` and `a2` in row A, then `b2` and `b3` in row B, so
      /// row A remembers `a2` and row B and the body remember `b3`.
      Future<void> visitBothRows(WidgetTester tester) async {
        await press(tester, LogicalKeyboardKey.tab);
        expect(focusedKey(), 'menu1');
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedKey(), 'a1');
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'b2');
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedKey(), 'b3');
      }

      testWidgets('lets the outermost entered region restore its card', (
        tester,
      ) async {
        final FocusNode menuNode = FocusNode();
        addTearDown(menuNode.dispose);
        await tester.pumpWidget(nestedHarness(menuNode));
        await visitBothRows(tester);

        await mouseClick(tester, find.byKey(const ValueKey('menu1')));
        expect(focusedKey(), 'menu1');

        // Traversal lands on a1 in row A, which remembers a2; the body was
        // entered too and its memory is b3.
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedKey(), 'b3');
      });

      testWidgets('restores each row moving between rows inside the body', (
        tester,
      ) async {
        final FocusNode menuNode = FocusNode();
        addTearDown(menuNode.dispose);
        await tester.pumpWidget(nestedHarness(menuNode));
        await visitBothRows(tester);

        // Geometrically a3 is above b3; row A remembers a2.
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'a2');

        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'b3');
      });
    });

    group('Reveal', () {
      testWidgets('scrolls a focused off-screen item into view with room for '
          'the lift and the ring', (tester) async {
        final nodes = ownedNodes(8);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          harness(nodes: nodes, count: 8, focusScale: 1.1),
        );

        nodes[4].requestFocus();
        await tester.pumpAndSettle();

        // item5 ends at 500. Lift (1.1 - 1) * 100 / 2 = 5, ring 3 + 2 = 5,
        // so its padded end sits at the 300 px viewport's edge at 210.
        expect(rowOffset(tester), closeTo(210, 0.01));
      });

      testWidgets('leaves the scroll offset alone when reveal is false', (
        tester,
      ) async {
        final nodes = ownedNodes(8);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          harness(nodes: nodes, count: 8, focusScale: 1.1, reveal: false),
        );

        nodes[4].requestFocus();
        await tester.pumpAndSettle();

        expect(rowOffset(tester), 0);
      });
    });

    group('Lifecycle', () {
      testWidgets('keeps its memory across a parent rebuild', (tester) async {
        await tester.pumpWidget(harness());
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(harness());
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item4');
      });

      testWidgets('leaves nothing behind that reacts to focus after unmount', (
        tester,
      ) async {
        await tester.pumpWidget(harness());
        await focusFourthItem(tester);
        await mouseClick(tester, find.byKey(const ValueKey('blank')));

        await tester.pumpWidget(const SizedBox());

        final FocusNode later = FocusNode();
        addTearDown(later.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Focus(focusNode: later, child: const SizedBox()),
          ),
        );
        later.requestFocus();
        await tester.pump();
        await press(tester, LogicalKeyboardKey.tab);

        expect(tester.takeException(), isNull);
        expect(later.hasPrimaryFocus, isTrue);
      });

      testWidgets('does nothing when no descendant can take focus', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: WFocusRegion(restoreId: 'empty', child: const Text('Empty')),
          ),
        );

        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(tester.takeException(), isNull);
        expect(find.text('Empty'), findsOneWidget);
      });
    });
  });
}
