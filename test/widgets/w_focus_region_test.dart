import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// A top region holding one anchor, and below it a region around a 300 px
/// wide horizontal row of 100 px anchors keyed `item1`, `item2` and so on.
///
/// [nodes] hands the row's anchors caller-owned nodes, and each anchor then
/// focuses its node on tap, the way a pointer app moves focus. [onTop] runs
/// when the top anchor is activated.
Widget harness({
  List<FocusNode>? nodes,
  VoidCallback? onTop,
  int count = 5,
  Key? rowKey,
  String? restoreId,
  bool reveal = true,
  bool remember = true,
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
                  onTap: onTop ?? () {},
                  child: const SizedBox(width: 100, height: 50),
                ),
              ),
              const SizedBox(height: 20),
              WFocusRegion(
                key: rowKey,
                restoreId: restoreId,
                reveal: reveal,
                remember: remember,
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
/// `b5`: the nesting a screen with a side menu builds. [bodyRemember] is the
/// body region's `remember`; the rows always remember.
Widget nestedHarness(FocusNode menuNode, {bool bodyRemember = true}) {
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
                remember: bodyRemember,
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

/// A column of [count] 100 px anchors keyed `<prefix>1`, `<prefix>2` and so
/// on; an anchor named in [nodes] takes that caller-owned node.
Widget page(String prefix, int count, Map<String, FocusNode> nodes) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (int i = 1; i <= count; i++)
        WAnchor(
          key: ValueKey<String>('$prefix$i'),
          focusNode: nodes['$prefix$i'],
          onTap: () {},
          child: const SizedBox(width: 100, height: 50),
        ),
    ],
  );
}

/// A `top` anchor above a region around a nested [Navigator], the content
/// area of a shell. The navigator's first page is `h1` to `h<homeCount>`;
/// a test pushes the detail page over it with [pushDetail].
Widget shellHarness({
  required GlobalKey<NavigatorState> navigatorKey,
  required ValueNotifier<int> homeCount,
  required FocusNode topNode,
  Map<String, FocusNode> nodes = const {},
  Key? regionKey,
  bool requestFocus = true,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WAnchor(
              key: const ValueKey<String>('top'),
              focusNode: topNode,
              onTap: () {},
              child: const SizedBox(width: 100, height: 50),
            ),
            WFocusRegion(
              key: regionKey,
              restoreId: 'shell/content',
              child: SizedBox(
                width: 300,
                height: 200,
                child: Navigator(
                  key: navigatorKey,
                  requestFocus: requestFocus,
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    pageBuilder: (context, animation, secondary) {
                      return ValueListenableBuilder<int>(
                        valueListenable: homeCount,
                        builder: (context, count, _) => page('h', count, nodes),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Pushes the `d1` to `d3` page over the shell's home page and lets it land.
Future<void> pushDetail(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigatorKey,
  Map<String, FocusNode> nodes,
) async {
  navigatorKey.currentState!.push(
    PageRouteBuilder<void>(
      pageBuilder: (context, animation, secondary) => page('d', 3, nodes),
    ),
  );
  await tester.pumpAndSettle();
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

      testWidgets('leaves focus where the handler of an Enter press sent it', (
        tester,
      ) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          harness(nodes: nodes, onTop: () => nodes[1].requestFocus()),
        );
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        await press(tester, LogicalKeyboardKey.enter);

        expect(focusedKey(), 'item2');
      });

      testWidgets('leaves programmatic focus alone after an arrow that moved '
          'nothing', (tester) async {
        final nodes = ownedNodes(5);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(harness(nodes: nodes));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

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

      testWidgets('counts the position in tree order when an earlier row '
          'loaded later', (tester) async {
        Widget page({required bool loaded, required String stateKey}) {
          Widget row(String prefix) {
            return Row(
              key: ValueKey<String>('row-$prefix'),
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 1; i <= 3; i++)
                  WAnchor(
                    key: ValueKey<String>('$prefix$i'),
                    onTap: () {},
                    child: const SizedBox(width: 100, height: 50),
                  ),
              ],
            );
          }

          return MaterialApp(
            home: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WAnchor(
                  key: const ValueKey<String>('top'),
                  onTap: () {},
                  child: const SizedBox(width: 100, height: 50),
                ),
                WFocusRegion(
                  key: ValueKey<String>(stateKey),
                  restoreId: 'home/body',
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [if (loaded) row('cw'), row('tr')],
                  ),
                ),
              ],
            ),
          );
        }

        // The continue row attaches its nodes after the trending row's.
        await tester.pumpWidget(page(loaded: false, stateKey: 'first'));
        await tester.pumpWidget(page(loaded: true, stateKey: 'first'));
        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedKey(), 'cw3');
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        await tester.pumpWidget(page(loaded: true, stateKey: 'second'));
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'cw3');
      });

      /// A row of five cards under a top control, with a stop named `notice`
      /// after the first card when [notice] is set.
      Widget noticeRow({required bool notice, required String stateKey}) {
        Widget stop(String key) => WAnchor(
          key: ValueKey<String>(key),
          onTap: () {},
          child: const SizedBox(width: 60, height: 50),
        );

        return MaterialApp(
          home: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              stop('top'),
              WFocusRegion(
                key: ValueKey<String>(stateKey),
                restoreId: 'home/row',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    stop('item1'),
                    if (notice) WFocusUncounted(child: stop('notice')),
                    for (int i = 2; i <= 5; i++) stop('item$i'),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      /// Presses Right until [key] holds focus, at most six times.
      Future<void> moveRightTo(WidgetTester tester, String key) async {
        for (int i = 0; i < 6 && focusedKey() != key; i++) {
          await press(tester, LogicalKeyboardKey.arrowRight);
        }
        expect(focusedKey(), key);
      }

      testWidgets('leaves an uncounted stop out of the stored index', (
        tester,
      ) async {
        await tester.pumpWidget(noticeRow(notice: true, stateKey: 'first'));
        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await moveRightTo(tester, 'item3');
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(noticeRow(notice: false, stateKey: 'second'));
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item3');
      });

      testWidgets('reaches an uncounted stop, returns to it while it is there '
          'and to the last counted one after', (tester) async {
        await tester.pumpWidget(noticeRow(notice: true, stateKey: 'first'));
        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await moveRightTo(tester, 'item3');
        await press(tester, LogicalKeyboardKey.arrowLeft);
        await press(tester, LogicalKeyboardKey.arrowLeft);
        expect(focusedKey(), 'notice');

        await press(tester, LogicalKeyboardKey.arrowUp);
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'notice');

        await press(tester, LogicalKeyboardKey.arrowUp);
        await tester.pumpWidget(noticeRow(notice: false, stateKey: 'second'));
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'item2');
      });

      testWidgets('lets traversal choose when only an uncounted stop was '
          'visited and is gone', (tester) async {
        await tester.pumpWidget(noticeRow(notice: true, stateKey: 'row'));
        // Straight onto the notice, so no counted card was ever remembered.
        Focus.of(
          tester.element(
            find.descendant(
              of: find.byKey(const ValueKey('notice')),
              matching: find.byType(SizedBox),
            ),
          ),
        ).requestFocus();
        await tester.pump();
        expect(focusedKey(), 'notice');
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        // The same State: the live node is gone and no index was written.
        await tester.pumpWidget(noticeRow(notice: false, stateKey: 'row'));
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'item1');
      });

      testWidgets('an uncounted button inside a WDiv keeps the column width', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: Scaffold(
                body: WDiv(
                  className: 'flex flex-col w-60',
                  children: [
                    WButton(
                      key: const ValueKey('counted'),
                      onTap: () {},
                      child: const WText('Home'),
                    ),
                    WDiv(
                      child: WFocusUncounted(
                        child: WButton(
                          key: const ValueKey('uncounted'),
                          onTap: () {},
                          child: const WText('Offer'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(
          tester.getSize(find.byKey(const ValueKey('counted'))).width,
          240,
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('uncounted'))).width,
          240,
        );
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

      testWidgets('counts no control of a route a push covered when it '
          'restores the stored index', (tester) async {
        final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
        final ValueNotifier<int> homeCount = ValueNotifier<int>(3);
        addTearDown(homeCount.dispose);
        final FocusNode topNode = FocusNode();
        addTearDown(topNode.dispose);
        final FocusNode detailNode = FocusNode();
        addTearDown(detailNode.dispose);
        final Map<String, FocusNode> nodes = {'d2': detailNode};
        Widget shell(String regionKey) => shellHarness(
          navigatorKey: navigatorKey,
          homeCount: homeCount,
          topNode: topNode,
          nodes: nodes,
          regionKey: ValueKey<String>(regionKey),
        );

        await tester.pumpWidget(shell('first'));
        await pushDetail(tester, navigatorKey, nodes);
        detailNode.requestFocus();
        await tester.pumpAndSettle();
        expect(focusedKey(), 'd2');
        topNode.requestFocus();
        await tester.pumpAndSettle();

        // A new region State over the same stack has only the stored index,
        // and the covered home page now builds one control fewer.
        homeCount.value = 2;
        await tester.pumpWidget(shell('second'));
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'd2');
      });

      testWidgets('restores no remembered control a push has since covered', (
        tester,
      ) async {
        final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
        final ValueNotifier<int> homeCount = ValueNotifier<int>(3);
        addTearDown(homeCount.dispose);
        final FocusNode topNode = FocusNode();
        addTearDown(topNode.dispose);
        final FocusNode homeNode = FocusNode();
        addTearDown(homeNode.dispose);
        final Map<String, FocusNode> nodes = {'h2': homeNode};
        await tester.pumpWidget(
          shellHarness(
            navigatorKey: navigatorKey,
            homeCount: homeCount,
            topNode: topNode,
            nodes: nodes,
            requestFocus: false,
          ),
        );
        homeNode.requestFocus();
        await tester.pumpAndSettle();
        topNode.requestFocus();
        await tester.pumpAndSettle();

        // The navigator leaves focus on `top`, so the region still remembers
        // h2, now on the covered page; the index (1) names d2 instead.
        await pushDetail(tester, navigatorKey, nodes);
        expect(focusedKey(), 'top');
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'd2');
      });

      testWidgets('restores a control inside a scope that only skips itself', (
        tester,
      ) async {
        final FocusNode topNode = FocusNode();
        addTearDown(topNode.dispose);
        final FocusNode thirdNode = FocusNode();
        addTearDown(thirdNode.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WAnchor(
                  key: const ValueKey<String>('top'),
                  focusNode: topNode,
                  onTap: () {},
                  child: const SizedBox(width: 100, height: 50),
                ),
                WFocusRegion(
                  // Flutter skips only the scope node itself here; its
                  // children stay traversable, unlike a covered route's.
                  child: FocusScope(
                    skipTraversal: true,
                    child: page('s', 3, {'s3': thirdNode}),
                  ),
                ),
              ],
            ),
          ),
        );
        thirdNode.requestFocus();
        await tester.pumpAndSettle();
        topNode.requestFocus();
        await tester.pumpAndSettle();

        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 's3');
      });

      testWidgets('restores a control in a skipped scope a nested navigator\'s '
          'overlay holds', (tester) async {
        final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
        final ValueNotifier<int> homeCount = ValueNotifier<int>(1);
        addTearDown(homeCount.dispose);
        final FocusNode topNode = FocusNode();
        addTearDown(topNode.dispose);
        final FocusNode thirdNode = FocusNode();
        addTearDown(thirdNode.dispose);
        await tester.pumpWidget(
          shellHarness(
            navigatorKey: navigatorKey,
            homeCount: homeCount,
            topNode: topNode,
          ),
        );

        // A popover inserted into the nearest Overlay lands in the nested
        // navigator's, so its scope's parent is the navigator's node too,
        // yet it is no route and its controls stay traversable.
        final OverlayEntry entry = OverlayEntry(
          builder: (context) => Align(
            alignment: Alignment.bottomLeft,
            child: FocusScope(
              skipTraversal: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 1; i <= 3; i++)
                    WAnchor(
                      key: ValueKey<String>('o$i'),
                      focusNode: i == 3 ? thirdNode : null,
                      onTap: () {},
                      child: const SizedBox(width: 50, height: 50),
                    ),
                ],
              ),
            ),
          ),
        );
        navigatorKey.currentState!.overlay!.insert(entry);
        await tester.pumpAndSettle();

        try {
          thirdNode.requestFocus();
          await tester.pumpAndSettle();
          expect(focusedKey(), 'o3');
          topNode.requestFocus();
          await tester.pumpAndSettle();

          await press(tester, LogicalKeyboardKey.arrowDown);

          expect(focusedKey(), 'o3');
        } finally {
          entry.remove();
          entry.dispose();
        }
      });
    });

    group('Without memory', () {
      testWidgets('lets traversal choose on keyboard re-entry', (tester) async {
        await tester.pumpWidget(harness(remember: false));
        await focusFourthItem(tester);

        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'top');

        // The item under `top` once the row scrolled to item4.
        await press(tester, LogicalKeyboardKey.arrowDown);
        expect(focusedKey(), 'item2');
      });

      testWidgets('stores no index under its restoreId', (tester) async {
        await tester.pumpWidget(
          harness(restoreId: 'home/row', remember: false),
        );
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(
          harness(restoreId: 'home/row', rowKey: const ValueKey('second')),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);

        // The new row starts unscrolled, so traversal's own pick is item1.
        expect(focusedKey(), 'item1');
      });

      testWidgets('drops what it remembered when memory is turned off', (
        tester,
      ) async {
        await tester.pumpWidget(harness(restoreId: 'home/row'));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(
          harness(restoreId: 'home/row', remember: false),
        );
        await tester.pumpWidget(
          harness(restoreId: 'home/row', rowKey: const ValueKey('second')),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item1');
      });

      testWidgets('drops the index stored under the id it had when memory is '
          'turned off with the id', (tester) async {
        await tester.pumpWidget(harness(restoreId: 'home/row'));
        await focusFourthItem(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);

        await tester.pumpWidget(harness(remember: false));
        await tester.pumpWidget(
          harness(restoreId: 'home/row', rowKey: const ValueKey('second')),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(focusedKey(), 'item1');
      });

      testWidgets('lets a row inside restore when the body does not remember', (
        tester,
      ) async {
        final FocusNode menuNode = FocusNode();
        addTearDown(menuNode.dispose);
        await tester.pumpWidget(nestedHarness(menuNode, bodyRemember: false));
        await press(tester, LogicalKeyboardKey.tab);
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.arrowRight);
        await press(tester, LogicalKeyboardKey.arrowDown);
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedKey(), 'b3');

        await mouseClick(tester, find.byKey(const ValueKey('menu1')));
        await press(tester, LogicalKeyboardKey.arrowRight);

        // Traversal lands in row A, which remembers a2; the body would have
        // sent focus back to b3.
        expect(focusedKey(), 'a2');
      });

      testWidgets('still reveals with room for the lift and the ring', (
        tester,
      ) async {
        final nodes = ownedNodes(8);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          harness(nodes: nodes, count: 8, focusScale: 1.1, remember: false),
        );

        nodes[4].requestFocus();
        await tester.pumpAndSettle();

        expect(rowOffset(tester), closeTo(210, 0.01));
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

        // Row A stood aside, so the card traversal passed through on the way
        // did not replace the one it remembers.
        await press(tester, LogicalKeyboardKey.arrowUp);
        expect(focusedKey(), 'a2');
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

    group('Traversal', () {
      testWidgets('keeps the order of the surrounding traversal policy', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: FocusTraversalGroup(
              policy: OrderedTraversalPolicy(),
              child: WFocusRegion(
                child: Row(
                  children: [
                    for (final int order in [2, 3, 1])
                      FocusTraversalOrder(
                        order: NumericFocusOrder(order.toDouble()),
                        child: WAnchor(
                          key: ValueKey<String>('x$order'),
                          onTap: () {},
                          child: const SizedBox(width: 100, height: 50),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );

        final List<String?> visited = [];
        for (int i = 0; i < 3; i++) {
          await press(tester, LogicalKeyboardKey.tab);
          visited.add(focusedKey());
        }

        expect(visited, ['x1', 'x2', 'x3']);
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

      testWidgets('leaves the scroll offset to the region nearest the focus', (
        tester,
      ) async {
        final nodes = ownedNodes(8);
        for (final node in nodes) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(
          WFocusRegion(child: harness(nodes: nodes, count: 8, reveal: false)),
        );

        nodes[4].requestFocus();
        await tester.pumpAndSettle();

        expect(rowOffset(tester), 0);
      });

      testWidgets('leaves the page where it is when a route opening inside it '
          'takes the focus', (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: WFocusRegion(
                child: SingleChildScrollView(
                  controller: scroll,
                  child: Column(
                    children: [
                      const SizedBox(height: 200),
                      SizedBox(
                        height: 800,
                        child: Navigator(
                          onGenerateRoute: (_) => PageRouteBuilder<void>(
                            pageBuilder: (_, _, _) => const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The route's scope holds the focus, and the page is 400 taller than
        // the window, so revealing the scope would scroll it.
        expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
        expect(
          FocusManager.instance.primaryFocus!.context!
              .findAncestorWidgetOfExactType<WFocusRegion>(),
          isNotNull,
        );
        expect(scroll.offset, 0);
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

      testWidgets('lets focus move elsewhere after unmount', (tester) async {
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
