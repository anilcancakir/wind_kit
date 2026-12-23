import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _bodyKey = Key('popover-body');

/// A panel with no `width` and no `w-*` token takes its content's width, which
/// only the measuring frame knows (#426).
void main() {
  setUp(WindParser.clearCache);

  /// Pumps a 390x844 window with a 40x40 trigger at [triggerLeft] and opens a
  /// popover whose content is [bodyWidth] wide, pinned only when [width] is set.
  Future<void> pump(
    WidgetTester tester, {
    required double triggerLeft,
    required PopoverAlignment alignment,
    double bodyWidth = 200,
    double? width,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Scaffold(
            body: Stack(
              children: <Widget>[
                Positioned(
                  left: triggerLeft,
                  top: 400,
                  child: WPopover(
                    alignment: alignment,
                    width: width,
                    className: 'bg-white dark:bg-gray-800',
                    triggerBuilder: (context, isOpen, isHovering) =>
                        const SizedBox(
                          width: 40,
                          height: 40,
                          child: WText('Trigger'),
                        ),
                    contentBuilder: (context, close) =>
                        SizedBox(key: _bodyKey, width: bodyWidth, height: 100),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Trigger'));
  }

  Rect panel(WidgetTester tester) => tester.getRect(find.byKey(_bodyKey));

  double opacity(WidgetTester tester) => tester
      .widgetList<Opacity>(
        find.ancestor(of: find.byKey(_bodyKey), matching: find.byType(Opacity)),
      )
      .first
      .opacity;

  group('an unpinned panel wider than its trigger', () {
    for (final (:String edge, :double left) in const [
      (edge: 'left', left: 8.0),
      (edge: 'right', left: 342.0),
    ]) {
      for (final PopoverAlignment alignment in PopoverAlignment.values) {
        testWidgets('$alignment near the $edge edge stays inside the window', (
          tester,
        ) async {
          await pump(tester, triggerLeft: left, alignment: alignment);
          await tester.pumpAndSettle();
          final Rect unpinned = panel(tester);

          expect(unpinned.width, 200);
          expect(unpinned.left, greaterThanOrEqualTo(0));
          expect(unpinned.right, lessThanOrEqualTo(390));

          await pump(
            tester,
            triggerLeft: left,
            alignment: alignment,
            width: 200,
          );
          await tester.pumpAndSettle();

          expect(unpinned, panel(tester), reason: 'placed as a pinned panel');
        });
      }
    }

    testWidgets('wider than the room on both sides stays inside', (
      tester,
    ) async {
      await pump(
        tester,
        triggerLeft: 175,
        alignment: PopoverAlignment.bottomLeft,
        bodyWidth: 300,
      );
      await tester.pumpAndSettle();

      expect(panel(tester).left, greaterThanOrEqualTo(0));
      expect(panel(tester).right, lessThanOrEqualTo(390));
    });

    testWidgets('is painted only at its final place', (tester) async {
      await pump(
        tester,
        triggerLeft: 342,
        alignment: PopoverAlignment.bottomCenter,
      );

      final List<Rect> painted = <Rect>[];
      for (int frame = 0; frame < 3; frame++) {
        await tester.pump();
        if (opacity(tester) > 0) painted.add(panel(tester));
      }

      // Hidden for the one measuring frame only.
      expect(painted, hasLength(2));
      expect(painted.first, painted.last);
      expect(painted.first.right, lessThanOrEqualTo(390));
    });
  });

  // A phone turned from landscape while the panel is open: the overlay lays the
  // panel out no wider than the window, whatever width was measured or asked.
  group('a window narrowed under an open panel', () {
    Future<Rect> narrowed(
      WidgetTester tester, {
      required PopoverAlignment alignment,
      required double? left,
      required double right,
      required double bodyWidth,
      String className = '',
    }) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: Scaffold(
              body: Stack(
                children: <Widget>[
                  Positioned(
                    left: left,
                    right: right,
                    top: 40,
                    child: WPopover(
                      alignment: alignment,
                      className: className,
                      triggerBuilder: (context, isOpen, isHovering) =>
                          const SizedBox(
                            width: 40,
                            height: 40,
                            child: WText('Trigger'),
                          ),
                      contentBuilder: (context, close) => SizedBox(
                        key: _bodyKey,
                        width: bodyWidth,
                        height: 100,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      return panel(tester);
    }

    testWidgets('keeps a panel wider than the new window inside it', (
      tester,
    ) async {
      final Rect rect = await narrowed(
        tester,
        alignment: PopoverAlignment.bottomRight,
        left: null,
        right: 8,
        bodyWidth: 600,
        className: 'max-w-md',
      );

      expect(rect.left, 0);
      expect(rect.right, 390);
    });

    testWidgets('keeps a panel as wide as its trigger on the trigger', (
      tester,
    ) async {
      final Rect rect = await narrowed(
        tester,
        alignment: PopoverAlignment.bottomLeft,
        left: 16,
        right: 16,
        bodyWidth: 100,
      );

      expect(rect.left, 16);
    });
  });

  group('an unpinned panel that already fits keeps its place', () {
    // The trigger spans 175 to 215.
    const cases = <({PopoverAlignment alignment, double left})>[
      (alignment: PopoverAlignment.bottomLeft, left: 175),
      (alignment: PopoverAlignment.bottomRight, left: 15),
      (alignment: PopoverAlignment.bottomCenter, left: 95),
      (alignment: PopoverAlignment.topLeft, left: 175),
      (alignment: PopoverAlignment.topRight, left: 15),
      (alignment: PopoverAlignment.topCenter, left: 95),
    ];

    for (final (:alignment, :left) in cases) {
      testWidgets('$alignment', (tester) async {
        await pump(tester, triggerLeft: 175, alignment: alignment);
        await tester.pumpAndSettle();

        expect(panel(tester).left, left);
      });
    }
  });
}
