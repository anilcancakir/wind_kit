import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// `-space-x-*` and `-space-y-*` pull each child after the first over the one
/// before it (#476). `gap-2` is 8 logical pixels in the default scale, so three
/// 40px faces under `-space-x-2` are 40 + 32 + 32 = 104 wide.
Widget wrapWithTheme(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  Brightness brightness = Brightness.light,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(brightness: brightness, syncWithSystem: false),
      child: Directionality(
        textDirection: direction,
        child: Center(child: child),
      ),
    ),
  );
}

const Key _row = ValueKey<String>('row');

Widget _face(String id, {double width = 40, double height = 40}) => SizedBox(
  key: ValueKey<String>(id),
  width: width,
  height: height,
  child: const ColoredBox(color: Color(0xFF000000)),
);

List<Widget> _faces([List<String> ids = const ['a', 'b', 'c']]) => [
  for (final String id in ids) _face(id),
];

Finder _byId(String id) => find.byKey(ValueKey<String>(id));

/// The left edge of [id] measured from the left edge of the row.
double _left(WidgetTester tester, String id) =>
    tester.getTopLeft(_byId(id)).dx - tester.getTopLeft(find.byKey(_row)).dx;

double _top(WidgetTester tester, String id) =>
    tester.getTopLeft(_byId(id)).dy - tester.getTopLeft(find.byKey(_row)).dy;

Size _size(WidgetTester tester) => tester.getSize(find.byKey(_row));

void main() {
  setUp(WindParser.clearCache);

  Future<void> pump(
    WidgetTester tester,
    String className, {
    List<Widget>? children,
    TextDirection direction = TextDirection.ltr,
    Brightness brightness = Brightness.light,
  }) async {
    await tester.pumpWidget(
      wrapWithTheme(
        WDiv(key: _row, className: className, children: children ?? _faces()),
        direction: direction,
        brightness: brightness,
      ),
    );
  }

  group('-space-x-*', () {
    testWidgets('overlaps each child over the one before it', (tester) async {
      await pump(tester, 'flex -space-x-2');

      expect(_size(tester).width, 104);
      expect(
        [
          for (final id in ['a', 'b', 'c']) _left(tester, id),
        ],
        [0, 32, 64],
      );
    });

    testWidgets('takes an arbitrary value', (tester) async {
      await pump(tester, 'flex -space-x-[6px]');

      expect(_size(tester).width, 108);
      expect(_left(tester, 'b'), 34);
    });

    testWidgets('mirrors from right to left', (tester) async {
      await pump(tester, 'flex -space-x-2', direction: TextDirection.rtl);

      expect(_size(tester).width, 104);
      expect(
        [
          for (final id in ['a', 'b', 'c']) _left(tester, id),
        ],
        [64, 32, 0],
      );
    });

    testWidgets('overlaps in the order drawn under flex-row-reverse', (
      tester,
    ) async {
      await pump(tester, 'flex flex-row-reverse -space-x-2');

      expect(_size(tester).width, 104);
      expect(
        [
          for (final id in ['a', 'b', 'c']) _left(tester, id),
        ],
        [64, 32, 0],
      );
    });

    testWidgets('overlaps in the order drawn under order-*', (tester) async {
      await pump(
        tester,
        'flex -space-x-2',
        children: const [
          WDiv(
            key: ValueKey<String>('a'),
            className: 'order-2 w-10 h-10 bg-black',
          ),
          WDiv(
            key: ValueKey<String>('b'),
            className: 'order-1 w-10 h-10 bg-black',
          ),
        ],
      );

      expect(_left(tester, 'b'), 0);
      expect(_left(tester, 'a'), 32);
      expect(
        _hitsAt(tester, const Offset(36, 20)),
        contains(tester.renderObject(_byId('a'))),
      );
      expect(
        _hitsAt(tester, const Offset(36, 20)),
        isNot(contains(tester.renderObject(_byId('b')))),
      );
    });

    testWidgets('paints and hits the later child on top', (tester) async {
      final List<String> taps = [];
      await pump(
        tester,
        'flex -space-x-2',
        children: [
          for (final String id in ['a', 'b', 'c'])
            GestureDetector(onTap: () => taps.add(id), child: _face(id)),
        ],
      );
      final Offset origin = tester.getTopLeft(find.byKey(_row));

      await tester.tapAt(origin + const Offset(36, 20));
      await tester.tapAt(origin + const Offset(68, 20));
      await tester.tapAt(origin + const Offset(10, 20));

      expect(taps, ['b', 'c', 'a']);
    });

    testWidgets('leaves one child and no child unchanged', (tester) async {
      await pump(tester, 'flex -space-x-2', children: _faces(['a']));
      expect(_size(tester).width, 40);

      await pump(tester, 'flex -space-x-2', children: const []);
      expect(_size(tester).width, 0);
    });

    testWidgets('shrinks a parent and places a sibling after it', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WDiv(
            className: 'flex',
            children: [
              WDiv(
                key: _row,
                className: 'flex -space-x-2 bg-black',
                children: _faces(),
              ),
              _face('after'),
            ],
          ),
        ),
      );

      expect(_size(tester).width, 104);
      expect(_left(tester, 'after'), 104);
    });

    testWidgets('answers intrinsic width with the same sum', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          IntrinsicWidth(
            child: WDiv(
              key: _row,
              className: 'flex -space-x-2',
              children: _faces(),
            ),
          ),
        ),
      );

      expect(_size(tester).width, 104);
    });

    for (final (String classes, Axis axis) in const <(String, Axis)>[
      ('flex -space-x-20', Axis.horizontal),
      ('flex flex-col -space-y-20', Axis.vertical),
    ]) {
      testWidgets('answers no negative intrinsic for "$classes"', (
        tester,
      ) async {
        await pump(tester, classes);
        final RenderBox flex = tester.renderObject<RenderBox>(
          find.byWidgetPredicate((Widget widget) => widget is Flex),
        );
        final bool horizontal = axis == Axis.horizontal;

        expect(
          horizontal
              ? flex.getMinIntrinsicWidth(double.infinity)
              : flex.getMinIntrinsicHeight(double.infinity),
          0,
        );
        expect(
          horizontal
              ? flex.getMaxIntrinsicWidth(double.infinity)
              : flex.getMaxIntrinsicHeight(double.infinity),
          0,
        );
      });
    }

    testWidgets('leaves room for a sibling of a flex pulled past nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          IntrinsicWidth(
            child: Row(
              key: _row,
              children: [
                WDiv(className: 'flex -space-x-20', children: _faces()),
                const SizedBox(width: 100, height: 40),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(_size(tester).width, 100);
    });

    testWidgets('justifies with the width the overlaps free', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 200,
            child: WDiv(
              key: _row,
              className: 'flex w-full justify-end -space-x-2',
              children: _faces(),
            ),
          ),
        ),
      );

      expect(_left(tester, 'a'), 96);
      expect(_left(tester, 'c'), 160);
    });

    testWidgets('spreads justify-around as negative margins would', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 200,
            child: WDiv(
              key: _row,
              className: 'flex w-full justify-around -space-x-2',
              children: _faces(),
            ),
          ),
        ),
      );

      // 96 free, 32 around each child, the overlap taken off between two.
      expect(_left(tester, 'a'), 16);
      expect(_left(tester, 'b'), 80);
      expect(_left(tester, 'c'), 144);
    });

    testWidgets('gives a flex-1 child the width the overlaps free', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          SizedBox(
            width: 200,
            child: WDiv(
              key: _row,
              className: 'flex w-full -space-x-2',
              children: [
                _face('a'),
                const WDiv(
                  key: ValueKey<String>('b'),
                  className: 'flex-1 h-10 bg-black',
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.getSize(_byId('b')).width, 168);
      expect(_left(tester, 'b'), 32);
    });

    testWidgets('takes no overlap for a hidden child', (tester) async {
      await pump(
        tester,
        'flex -space-x-2',
        children: [
          const WDiv(className: 'hidden', child: Text('x')),
          _face('a'),
          const WDiv(className: 'hidden', child: Text('y')),
          _face('b'),
          const WDiv(className: 'hidden', child: Text('z')),
        ],
      );

      expect(_size(tester).width, 72);
      expect(_left(tester, 'a'), 0);
      expect(_left(tester, 'b'), 32);
    });

    testWidgets('takes no overlap for a child hidden by its style', (
      tester,
    ) async {
      await pump(
        tester,
        'flex -space-x-2',
        children: [
          const WDiv(style: WindStyle(isHidden: true), child: Text('x')),
          _face('a'),
          _face('b'),
        ],
      );

      expect(_size(tester).width, 72);
      expect(_left(tester, 'a'), 0);
    });

    testWidgets('takes no overlap for a child the anchor around hides', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            states: const {'selected'},
            child: WDiv(
              key: _row,
              className: 'flex -space-x-2',
              children: [
                const WDiv(className: 'selected:hidden', child: Text('x')),
                _face('a'),
                _face('b'),
              ],
            ),
          ),
        ),
      );

      expect(_size(tester).width, 72);
      expect(_left(tester, 'a'), 0);
    });

    testWidgets('takes no overlap for a hidden child of a reversed column', (
      tester,
    ) async {
      await pump(
        tester,
        'flex flex-col-reverse -space-y-2',
        children: [
          _face('a'),
          const WDiv(className: 'hidden', child: Text('x')),
          _face('b'),
        ],
      );

      expect(_size(tester).height, 72);
      expect(_top(tester, 'b'), 0);
      expect(_top(tester, 'a'), 32);
    });

    for (final (String name, Widget hidden) in <(String, Widget)>[
      ('a WCard', const WCard(className: 'hidden', child: Text('x'))),
      (
        'a WCard under a WAnchor',
        const WAnchor(
          child: WCard(className: 'hidden', child: Text('x')),
        ),
      ),
      (
        'a WBadge under a WAnchor',
        const WAnchor(child: WBadge('x', className: 'hidden')),
      ),
      ('a WSpacer', const WSpacer(className: 'hidden w-4')),
      (
        'a WDiv under a disabled WAnchor',
        const WAnchor(
          isDisabled: true,
          child: WDiv(className: 'disabled:hidden', child: Text('x')),
        ),
      ),
    ]) {
      testWidgets('takes no overlap for $name that is hidden', (tester) async {
        await pump(
          tester,
          'flex -space-x-2',
          children: [hidden, _face('a'), _face('b')],
        );

        expect(_size(tester).width, 72);
        expect(_left(tester, 'a'), 0);
      });
    }

    for (final (String name, Widget shown) in <(String, Widget)>[
      (
        'a WText that reads no state of the anchor around it',
        const WAnchor(
          states: {'selected'},
          child: WText('', className: 'selected:hidden w-10'),
        ),
      ),
      (
        'a WSpacer that reads no state of the anchor around it',
        const WAnchor(
          states: {'selected'},
          child: WSpacer(className: 'selected:hidden w-10 h-10'),
        ),
      ),
      (
        'a WDiv that draws its own anchor',
        const WAnchor(
          states: {'selected'},
          child: WDiv(
            className: 'selected:hidden hover:opacity-50 w-10 h-10',
            child: SizedBox(),
          ),
        ),
      ),
    ]) {
      testWidgets('takes the overlap of $name', (tester) async {
        await pump(
          tester,
          'flex -space-x-2',
          children: [shown, _face('a'), _face('b')],
        );

        final double width = tester.getSize(find.byWidget(shown)).width;
        expect(_size(tester).width, width + 64);
      });
    }

    testWidgets('takes the overlap under a disabled row of an enabled button', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            isDisabled: true,
            child: WDiv(
              key: _row,
              className: 'flex -space-x-2',
              children: [
                WAnchor(
                  onTap: () {},
                  child: const WDiv(
                    className: 'disabled:hidden w-10 h-10',
                    child: SizedBox(),
                  ),
                ),
                _face('a'),
                _face('b'),
              ],
            ),
          ),
        ),
      );

      expect(_size(tester).width, 104);
    });

    testWidgets('takes no overlap for a child a press on its anchor hides', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: WDiv(
              key: _row,
              className: 'flex -space-x-2',
              children: [
                const WDiv(
                  className: 'active:hidden w-10 h-10',
                  child: SizedBox(),
                ),
                _face('a'),
                _face('b'),
              ],
            ),
          ),
        ),
      );
      expect(_size(tester).width, 104);

      final TestGesture press = await tester.startGesture(
        tester.getCenter(_byId('b')),
      );
      await tester.pumpAndSettle();

      expect(_size(tester).width, 72);

      await press.up();
      await tester.pumpAndSettle();

      expect(_size(tester).width, 104);
    });

    testWidgets(
      'keeps the overlap of a tappable child while the card around it '
      'is pressed',
      (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WAnchor(
              onTap: () {},
              child: WDiv(
                key: _row,
                className: 'flex -space-x-2',
                children: [
                  WAnchor(
                    onTap: () {},
                    child: const WDiv(
                      className: 'active:hidden w-10 h-10',
                      child: SizedBox(),
                    ),
                  ),
                  _face('a'),
                  _face('b'),
                ],
              ),
            ),
          ),
        );

        final TestGesture press = await tester.startGesture(
          tester.getCenter(_byId('b')),
        );
        await tester.pumpAndSettle();

        expect(_size(tester).width, 104);

        await press.up();
      },
    );

    testWidgets('takes no overlap for a child a theme alias hides on a press', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(aliases: const {'press-away': 'active:hidden'}),
            child: Center(
              child: WAnchor(
                onTap: () {},
                child: WDiv(
                  key: _row,
                  className: 'flex -space-x-2',
                  children: [
                    const WAnchor(
                      child: WDiv(
                        className: 'press-away w-10 h-10',
                        child: SizedBox(),
                      ),
                    ),
                    _face('a'),
                    _face('b'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(_size(tester).width, 104);

      final TestGesture press = await tester.startGesture(
        tester.getCenter(_byId('b')),
      );
      await tester.pumpAndSettle();

      expect(_size(tester).width, 72);

      await press.up();
    });

    testWidgets('takes no overlap for a child its focused anchor hides', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WAnchor(
            onTap: () {},
            child: WDiv(
              key: _row,
              className: 'flex -space-x-2',
              children: [
                const WDiv(
                  className: 'focus:hidden w-10 h-10',
                  child: SizedBox(),
                ),
                _face('a'),
                _face('b'),
              ],
            ),
          ),
        ),
      );
      expect(_size(tester).width, 104);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      expect(_size(tester).width, 72);
    });

    testWidgets('takes the overlap of a child whose block shows it again', (
      tester,
    ) async {
      await pump(
        tester,
        'flex -space-x-2',
        children: [
          const WDiv(
            className: 'block w-10 h-10',
            style: WindStyle(isHidden: true),
          ),
          _face('a'),
          _face('b'),
        ],
      );

      expect(_size(tester).width, 104);
    });

    // A theme colour may be called `space`: `text-space-900` overlaps nothing.
    for (final String direction in const ['flex-row', 'flex-col']) {
      testWidgets('leaves a $direction field alone when a colour called space '
          'arrives', (tester) async {
        Widget tree(String colour) => wrapWithTheme(
          WDiv(
            className: 'flex $direction $colour',
            children: const [
              SizedBox(width: 200, child: WInput()),
              Text('x'),
            ],
          ),
        );
        await tester.pumpWidget(tree(''));
        final State field = tester.state(find.byType(EditableText));

        await tester.pumpWidget(tree('text-space-900'));

        expect(tester.state(find.byType(EditableText)), same(field));
      });
    }

    for (final String justify in const ['justify-around', 'justify-evenly']) {
      testWidgets('keeps $justify positions beside a colour called space', (
        tester,
      ) async {
        Future<List<double>> lefts(String colour) async {
          await pump(
            tester,
            'flex w-full gap-10 $justify $colour',
            children: [_face('a'), _face('b')],
          );

          return [_left(tester, 'a'), _left(tester, 'b')];
        }

        final List<double> plain = await lefts('bg-red-500');

        expect(await lefts('bg-space-900'), plain);
      });
    }

    testWidgets('follows dark: and md: prefixes, keeping each State', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const String className = 'flex space-x-2 md:-space-x-2 dark:-space-x-1';
      const List<Widget> children = [
        _Stateful(key: ValueKey<String>('a')),
        _Stateful(key: ValueKey<String>('b')),
      ];

      await pump(tester, className, children: children);
      expect(_left(tester, 'b'), 48);
      final State<_Stateful> first = tester.state(_byId('b'));

      tester.view.physicalSize = const Size(900, 800);
      await pump(tester, className, children: children);
      expect(_left(tester, 'b'), 32);
      expect(tester.state<State<_Stateful>>(_byId('b')), same(first));

      await pump(
        tester,
        className,
        children: children,
        brightness: Brightness.dark,
      );
      expect(_left(tester, 'b'), 36);
      expect(tester.state<State<_Stateful>>(_byId('b')), same(first));
    });

    testWidgets('builds a plain Row without a negative class', (tester) async {
      await pump(tester, 'flex space-x-2');

      final RenderObject row = tester.renderObject(find.byType(Row));
      expect(row.runtimeType, RenderFlex);
    });
  });

  group('-space-y-*', () {
    testWidgets('overlaps the children of a flex-col', (tester) async {
      await pump(tester, 'flex flex-col -space-y-2');

      expect(_size(tester).height, 104);
      expect(
        [
          for (final id in ['a', 'b', 'c']) _top(tester, id),
        ],
        [0, 32, 64],
      );
    });

    testWidgets('overlaps the children of a block div', (tester) async {
      await pump(tester, '-space-y-[6px]');

      expect(tester.takeException(), isNull);
      expect(_size(tester).height, 108);
      expect(_top(tester, 'b'), 34);
    });

    testWidgets('keeps mt-auto at the bottom', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WDiv(
            key: _row,
            className: 'flex flex-col h-[200px] -space-y-2',
            children: [
              _face('a'),
              _face('b'),
              const WDiv(
                key: ValueKey<String>('c'),
                className: 'mt-auto w-10 h-10 bg-black',
              ),
            ],
          ),
        ),
      );

      expect(_top(tester, 'b'), 32);
      expect(_top(tester, 'c'), 160);
    });

    testWidgets('leaves a space-x class of a flex-col alone', (tester) async {
      await pump(tester, 'flex flex-col -space-x-2');

      expect(_size(tester), const Size(40, 120));
    });
  });

  group('wrap and grid', () {
    for (final String display in ['wrap', 'grid grid-cols-3', 'flex-wrap']) {
      testWidgets('$display drops a negative space class', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: 300,
              child: WDiv(
                key: _row,
                className: '$display -space-x-2 -space-y-2',
                children: _faces(),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(_top(tester, 'c'), 0);
        expect(
          _left(tester, 'b') - _left(tester, 'a'),
          display.startsWith('grid') ? 100 : 40,
        );
      });
    }
  });
}

/// The render objects under [at], measured from the row, top first.
Iterable<RenderObject> _hitsAt(WidgetTester tester, Offset at) {
  final HitTestResult result = tester.hitTestOnBinding(
    tester.getTopLeft(find.byKey(_row)) + at,
  );

  return result.path.map((entry) => entry.target).whereType<RenderObject>();
}

class _Stateful extends StatefulWidget {
  const _Stateful({super.key});

  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState extends State<_Stateful> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 40, height: 40);
}
