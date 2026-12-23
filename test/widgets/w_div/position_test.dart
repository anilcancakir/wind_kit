import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme.
///
/// Note: Scaffold is intentionally omitted here because several tests assert
/// [find.bySubtype] of [Stack] with [findsOneWidget]; Scaffold internally renders
/// its own Stack, which would cause those assertions to fail.
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(data: WindThemeData(), child: child),
  );
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  group('WDiv Position — Stack/Positioned rendering', () {
    testWidgets('relative parent with children renders Stack widget in tree', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'relative',
            children: [WText('Child 1'), WText('Child 2')],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.bySubtype<Stack>(), findsOneWidget);
    });

    testWidgets(
      'absolute child inside relative parent renders Positioned widget',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'relative',
              children: [
                WText('Normal child'),
                WDiv(className: 'absolute', child: WText('Absolute child')),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.bySubtype<Stack>(), findsOneWidget);
        expect(find.byType(Positioned), findsOneWidget);
      },
    );

    testWidgets(
      'mixed layout: relative flex parent with normal + absolute children',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: 400,
              height: 400,
              child: const WDiv(
                className: 'relative flex flex-row',
                children: [
                  WText('Normal 1'),
                  WText('Normal 2'),
                  WDiv(
                    className: 'absolute bottom-4 right-4',
                    child: WText('Absolute'),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        // Stack wraps everything
        expect(find.bySubtype<Stack>(), findsOneWidget);

        // Normal children rendered in a Row (flex-row)
        expect(find.byType(Row), findsOneWidget);

        // Absolute child wrapped in Positioned
        final positionedFinder = find.byType(Positioned);
        expect(positionedFinder, findsOneWidget);

        final positioned = tester.widget<Positioned>(positionedFinder);
        expect(positioned.bottom, 16.0); // bottom-4 = 4 * 4 = 16
        expect(positioned.right, 16.0); // right-4 = 4 * 4 = 16
      },
    );

    testWidgets('absolute inset-0 renders Positioned with all 4 sides = 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'relative',
            children: [
              WText('Background'),
              WDiv(className: 'absolute inset-0', child: WText('Overlay')),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      final positionedFinder = find.byType(Positioned);
      expect(positionedFinder, findsOneWidget);

      final positioned = tester.widget<Positioned>(positionedFinder);
      expect(positioned.top, 0.0);
      expect(positioned.right, 0.0);
      expect(positioned.bottom, 0.0);
      expect(positioned.left, 0.0);
    });

    testWidgets('absolute child skips Expanded/Flexible wrapping', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'relative',
            children: [
              WDiv(
                className: 'absolute top-4 left-2',
                child: WText('Positioned'),
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      // Should have Positioned, NOT Expanded or Flexible
      expect(find.byType(Positioned), findsOneWidget);
      expect(find.byType(Expanded), findsNothing);
      expect(find.byType(Flexible), findsNothing);

      final positioned = tester.widget<Positioned>(find.byType(Positioned));
      expect(positioned.top, 16.0); // top-4 = 16
      expect(positioned.left, 8.0); // left-2 = 8
    });

    testWidgets('single child with relative wraps in Stack', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(className: 'relative', child: WText('Single child')),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.bySubtype<Stack>(), findsOneWidget);
    });

    testWidgets('relative without any absolute children still renders Stack', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const WDiv(
            className: 'relative',
            children: [WText('Normal 1'), WText('Normal 2')],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.bySubtype<Stack>(), findsOneWidget);
      expect(find.byType(Positioned), findsNothing);
    });

    testWidgets(
      'negative offset: absolute -top-2 renders Positioned(top: -8.0)',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WDiv(
              className: 'relative',
              children: [
                WText('Content'),
                WDiv(
                  className: 'absolute -top-2',
                  child: WText('Negative offset'),
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        final positionedFinder = find.byType(Positioned);
        expect(positionedFinder, findsOneWidget);

        final positioned = tester.widget<Positioned>(positionedFinder);
        expect(positioned.top, -8.0); // -top-2 = -(2 * 4) = -8
      },
    );
  });

  group('WDiv Position: percentage insets', () {
    const Key parent = Key('parent');
    const Key target = Key('target');

    Widget relativeBox(String childClassName) {
      return wrapWithTheme(
        Center(
          child: WDiv(
            key: parent,
            className: 'relative w-[400px] h-[200px]',
            children: [
              WDiv(
                className: childClassName,
                child: const SizedBox(key: target, width: 20, height: 10),
              ),
            ],
          ),
        ),
      );
    }

    Offset offsetOf(WidgetTester tester) =>
        tester.getTopLeft(find.byKey(target)) -
        tester.getTopLeft(find.byKey(parent));

    testWidgets('left-[50%] positions at half the relative box width', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute left-[50%]'));

      expect(tester.takeException(), isNull);
      expect(offsetOf(tester), const Offset(200, 0));
    });

    testWidgets('top resolves against the height, right against the width', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute top-[25%] right-[10%]'));

      // right edge at 400 - 40 = 360, so the 20 wide child starts at 340.
      expect(offsetOf(tester), const Offset(340, 50));
    });

    testWidgets('bottom-[10%] measures up from the bottom edge', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute bottom-[10%] left-4'));

      // 200 - 20 - 10 = 170.
      expect(offsetOf(tester), const Offset(16, 170));
    });

    testWidgets('a negative percentage pulls the child outside', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute -left-[10%] -top-[5%]'));

      expect(offsetOf(tester), const Offset(-40, -10));
    });

    testWidgets('inset-x-[10%] stretches between both percentages', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          Center(
            child: WDiv(
              key: parent,
              className: 'relative w-[400px] h-[200px]',
              children: const [
                WDiv(
                  className: 'absolute inset-x-[10%] inset-y-[25%]',
                  child: SizedBox.expand(key: target),
                ),
              ],
            ),
          ),
        ),
      );

      final Rect rect = tester.getRect(find.byKey(target));
      final Offset origin = tester.getTopLeft(find.byKey(parent));
      expect(rect.shift(-origin), const Rect.fromLTRB(40, 50, 360, 150));
    });

    testWidgets(
      'a percentage resolves against the stack, not its constraints',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Center(
              child: WDiv(
                key: parent,
                className: 'relative',
                children: const [
                  SizedBox(width: 100, height: 60),
                  WDiv(
                    className: 'absolute left-[50%] top-[50%]',
                    child: SizedBox(key: target, width: 10, height: 10),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(offsetOf(tester), const Offset(50, 30));
      },
    );

    testWidgets('a single absolute child resolves its percentage too', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const Center(
            child: SizedBox(
              key: parent,
              width: 400,
              height: 200,
              child: WDiv(
                className: 'relative',
                child: WDiv(
                  className: 'absolute left-[25%]',
                  child: SizedBox(key: target, width: 10, height: 10),
                ),
              ),
            ),
          ),
        ),
      );

      expect(offsetOf(tester), const Offset(100, 0));
    });

    testWidgets('a breakpoint flip to a percentage keeps the child state', (
      tester,
    ) async {
      Widget app(double screenWidth) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(screenWidth, 600)),
          child: WindTheme(
            data: WindThemeData(),
            child: const Center(
              child: WDiv(
                key: parent,
                className: 'relative w-[400px] h-[200px]',
                children: [
                  WDiv(
                    className: 'absolute left-4 md:left-[50%]',
                    child: _StateProbe(key: target),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(600));
      final State before = tester.state(find.byKey(target));
      expect(offsetOf(tester), const Offset(16, 0));

      await tester.pumpWidget(app(1000));

      expect(tester.state(find.byKey(target)), same(before));
      expect(offsetOf(tester), const Offset(200, 0));
    });

    testWidgets('an alias holding a percentage offset keeps the child state', (
      tester,
    ) async {
      Widget app(double screenWidth) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(screenWidth, 600)),
          child: WindTheme(
            data: WindThemeData(aliases: const {'mid': 'left-[50%]'}),
            child: const Center(
              child: WDiv(
                key: parent,
                className: 'relative w-[400px] h-[200px]',
                children: [
                  WDiv(
                    className: 'absolute left-4 md:mid',
                    child: _StateProbe(key: target),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(600));
      final State before = tester.state(find.byKey(target));
      expect(offsetOf(tester), const Offset(16, 0));

      await tester.pumpWidget(app(1000));

      expect(tester.state(find.byKey(target)), same(before));
      expect(offsetOf(tester), const Offset(200, 0));
    });

    testWidgets('no horizontal offset follows the stack start in LTR', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute top-[10%]'));

      expect(offsetOf(tester), const Offset(0, 20));
    });

    testWidgets('no horizontal offset follows the stack start in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: WDiv(
                key: parent,
                className: 'relative w-[400px] h-[200px]',
                children: const [
                  WDiv(
                    className: 'absolute top-[10%]',
                    child: SizedBox(key: target, width: 20, height: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // topStart resolves to the right edge: 400 - 20.
      expect(offsetOf(tester), const Offset(380, 20));
    });

    // A pixel offset is placed by `RenderStack` itself, so it is the reference
    // for the axis the class leaves open.
    for (final (String placement, Offset open) in [
      ('place-items-center', const Offset(90, 95)),
      ('place-items-end', const Offset(180, 190)),
    ]) {
      for (final TextDirection direction in TextDirection.values) {
        for (final bool single in [true, false]) {
          testWidgets('an open axis follows $placement in ${direction.name} '
              '(${single ? 'child' : 'children'})', (tester) async {
            Future<Offset> place(String className) async {
              WindParser.clearCache();
              final Widget item = WDiv(
                className: 'absolute $className',
                child: const SizedBox(key: target, width: 20, height: 10),
              );
              await tester.pumpWidget(
                wrapWithTheme(
                  Directionality(
                    textDirection: direction,
                    child: Center(
                      child: WDiv(
                        key: parent,
                        className: 'relative w-[200px] h-[200px] $placement',
                        child: single ? item : null,
                        children: single ? null : [item],
                      ),
                    ),
                  ),
                ),
              );

              return offsetOf(tester);
            }

            final double dx = direction == TextDirection.rtl
                ? 180 - open.dx
                : open.dx;
            expect(await place('top-2'), Offset(dx, 8));
            expect(await place('top-[10%]'), Offset(dx, 20));
            expect(await place('left-[10%]'), Offset(20, open.dy));
          });
        }
      }
    }

    testWidgets('a pixel-only child keeps its plain Positioned', (
      tester,
    ) async {
      await tester.pumpWidget(relativeBox('absolute left-4'));

      expect(find.byType(CustomSingleChildLayout), findsNothing);
      expect(tester.widget<Positioned>(find.byType(Positioned)).left, 16);
    });
  });
}

/// A child whose [State] identity shows whether its subtree was remounted.
class _StateProbe extends StatefulWidget {
  const _StateProbe({super.key});

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 10);
}
