import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/wind_kit.dart';

/// `position: relative` does not change how a flex container places its
/// children: a height or a width of the box reaches the row and the column.
void main() {
  setUp(WindParser.clearCache);

  const Key box = Key('box');
  const Key inFlow = Key('in-flow');
  const Key overlay = Key('overlay');

  Future<void> pump(
    WidgetTester tester,
    String className, {
    List<Widget> after = const <Widget>[],
  }) {
    return tester.pumpWidget(
      WindTheme(
        data: WindThemeData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: WDiv(
              key: box,
              className: className,
              children: [
                const SizedBox(key: inFlow, width: 20, height: 10),
                ...after,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Offset childOffset(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(inFlow)) -
      tester.getTopLeft(find.byKey(box));

  const List<(String, Offset)> placements = <(String, Offset)>[
    ('flex flex-row items-center min-h-11', Offset(0, 17)),
    ('flex flex-row items-center h-11', Offset(0, 17)),
    ('flex flex-row items-end h-11', Offset(0, 34)),
    ('flex flex-row items-center min-h-11 w-40', Offset(0, 17)),
    ('flex flex-row justify-center items-center h-11 w-40', Offset(70, 17)),
    ('flex flex-row justify-end w-40', Offset(140, 0)),
    ('flex flex-col justify-center min-h-11', Offset(0, 17)),
    ('flex flex-col justify-end h-11', Offset(0, 34)),
    ('flex flex-col items-center w-40', Offset(70, 0)),
    ('wrap justify-center w-40', Offset(70, 0)),
  ];

  for (final (String className, Offset expected) in placements) {
    testWidgets('"$className" places its child as it does without `relative`', (
      tester,
    ) async {
      await pump(tester, className);
      final Size plain = tester.getSize(find.byKey(box));
      expect(childOffset(tester), expected);

      await pump(tester, 'relative $className');
      expect(childOffset(tester), expected);
      expect(tester.getSize(find.byKey(box)), plain);

      await pump(
        tester,
        'relative $className',
        after: const [
          WDiv(
            key: overlay,
            className: 'absolute inset-0',
            child: SizedBox.expand(),
          ),
        ],
      );
      expect(childOffset(tester), expected);
      expect(tester.getSize(find.byKey(box)), plain);
      expect(
        tester.getRect(find.byKey(overlay)),
        tester.getRect(find.byKey(box)),
      );
    });
  }

  for (final String className in const [
    'relative flex flex-row items-center h-11 w-40',
    'relative flex flex-col h-40 w-40',
    'relative wrap h-40 w-40',
  ]) {
    testWidgets('a bare `absolute` child of "$className" keeps its own size '
        'and leaves the taps beside it', (tester) async {
      Future<void> pumpOverlay(String offset, ValueChanged<int> onTap) =>
          tester.pumpWidget(
            WindTheme(
              data: WindThemeData(),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Center(
                  child: WDiv(
                    key: box,
                    className: className,
                    children: [
                      GestureDetector(
                        onTap: () => onTap(1),
                        child: const ColoredBox(
                          color: Color(0xFF000000),
                          child: SizedBox(key: inFlow, width: 40, height: 20),
                        ),
                      ),
                      WDiv(
                        className: 'absolute $offset w-3 h-3 bg-red-500',
                        child: const _Kept(key: overlay),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

      int taps = 0;
      await pumpOverlay('', (int tap) => taps += tap);
      expect(
        tester.getRect(find.byKey(overlay)),
        tester.getTopLeft(find.byKey(box)) & const Size(12, 12),
      );
      await tester.tapAt(
        tester.getBottomRight(find.byKey(inFlow)) - const Offset(2, 2),
      );
      expect(taps, 1);

      // An offset that a breakpoint brings keeps the State of the child.
      final State before = tester.state(find.byKey(overlay));
      await pumpOverlay('top-2 left-1', (_) {});
      expect(
        tester.getTopLeft(find.byKey(overlay)) -
            tester.getTopLeft(find.byKey(box)),
        const Offset(4, 8),
      );
      expect(tester.state(find.byKey(overlay)), same(before));
    });
  }

  testWidgets('a relative flex with no size takes the size of its content', (
    tester,
  ) async {
    await pump(tester, 'relative flex flex-row items-center');

    expect(tester.getSize(find.byKey(box)), const Size(20, 10));
  });

  testWidgets('justify-between spreads a relative column with a height', (
    tester,
  ) async {
    await pump(
      tester,
      'relative flex flex-col justify-between h-40',
      after: const [SizedBox(key: overlay, width: 20, height: 10)],
    );

    expect(childOffset(tester).dy, 0);
    expect(
      tester.getBottomLeft(find.byKey(overlay)).dy,
      tester.getBottomLeft(find.byKey(box)).dy,
    );
  });

  testWidgets('mt-auto pushes to the end of a relative column with a height', (
    tester,
  ) async {
    await pump(
      tester,
      'relative flex flex-col h-40',
      after: const [
        WDiv(
          className: 'mt-auto',
          child: SizedBox(key: overlay, width: 20, height: 10),
        ),
      ],
    );

    expect(
      tester.getBottomLeft(find.byKey(overlay)).dy,
      tester.getBottomLeft(find.byKey(box)).dy,
    );
  });

  testWidgets('mt-auto works in a relative cell of a stretched grid', (
    tester,
  ) async {
    // The tall neighbour gives the row its height.
    await tester.pumpWidget(
      WindTheme(
        data: WindThemeData(),
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: WDiv(
              key: box,
              className: 'grid grid-cols-2 items-stretch w-40',
              children: [
                SizedBox(width: 20, height: 100),
                WDiv(
                  className: 'relative flex flex-col',
                  children: [
                    WDiv(
                      className: 'mt-auto',
                      child: SizedBox(key: overlay, width: 20, height: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(
      tester.getBottomLeft(find.byKey(overlay)).dy,
      tester.getBottomLeft(find.byKey(box)).dy,
    );
  });

  testWidgets('place-items-* still decides where the content of a box sits', (
    tester,
  ) async {
    await pump(tester, 'relative flex flex-row w-40 h-40 place-items-center');

    expect(childOffset(tester), const Offset(70, 75));
  });

  testWidgets('a block keeps the size its child asks for', (tester) async {
    await pump(tester, 'relative w-40 h-40');

    expect(tester.getSize(find.byKey(inFlow)), const Size(20, 10));
  });
}

class _Kept extends StatefulWidget {
  const _Kept({super.key});

  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState extends State<_Kept> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
