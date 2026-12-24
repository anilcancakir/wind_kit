import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _box = Key('box');

const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);
const Color _white = Color(0xFFFFFFFF);

const String _scrim = 'absolute inset-0 bg-[#ff0000]';

Widget wrapWithTheme(Widget child, {WindThemeData? theme}) {
  return MaterialApp(
    home: WindTheme(
      data: theme ?? WindThemeData(),
      child: ColoredBox(
        color: _white,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(key: _box, child: child),
        ),
      ),
    ),
  );
}

/// The colour the box paints at [at], from its own top left.
Future<Color> _colorAt(WidgetTester tester, Offset at) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(_box));

  return (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData bytes = (await image.toByteData())!;
    final int offset = (at.dy.toInt() * image.width + at.dx.toInt()) * 4;
    image.dispose();

    return Color.fromARGB(
      bytes.getUint8(offset + 3),
      bytes.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
  }))!;
}

/// Pumps a `relative` box of [children] and returns the colour of its middle.
Future<Color> _paint(
  WidgetTester tester,
  List<Widget> children, {
  String className = 'relative',
  WindThemeData? theme,
}) async {
  await tester.pumpWidget(
    wrapWithTheme(
      WDiv(className: className, children: children),
      theme: theme,
    ),
  );
  expect(tester.takeException(), isNull);

  return _colorAt(tester, const Offset(20, 10));
}

void main() {
  setUp(WindParser.clearCache);

  group('a text with a link in a relative box (#453)', () {
    for (final (String className, Color painted) in [
      ('', _red),
      ('relative', _red),
      ('z-10', _green),
      ('relative z-10', _green),
    ]) {
      testWidgets('"$className" before a scrim is painted in its order', (
        tester,
      ) async {
        final Color color = await _paint(tester, [
          WText.rich([
            const WSpan('Read '),
            WSpan('terms', onTap: () {}),
          ], className: '$className w-10 h-10 bg-[#00ff00] text-transparent'),
          const WDiv(className: _scrim),
        ]);

        expect(tester.takeException(), isNull);
        expect(color, painted);
      });
    }

    testWidgets('"relative" after a scrim is painted over it', (tester) async {
      final Color color = await _paint(tester, [
        const WDiv(className: _scrim),
        WText.rich([
          WSpan('terms', onTap: () {}),
        ], className: 'relative w-10 h-10 bg-[#00ff00] text-transparent'),
      ]);

      expect(tester.takeException(), isNull);
      expect(color, _green);
    });
  });

  group('an in-flow child of a relative box (#418)', () {
    testWidgets(
      'without relative or z-* is painted under an absolute sibling',
      (tester) async {
        expect(
          await _paint(tester, const [
            WDiv(className: _scrim),
            WDiv(className: 'w-10 h-10 bg-[#00ff00]'),
          ]),
          _red,
        );
      },
    );

    testWidgets('marked relative is painted over an earlier absolute sibling', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(className: 'relative w-10 h-10 bg-[#00ff00]'),
        ]),
        _green,
      );
      expect(tester.getSize(find.byKey(_box)), const Size(40, 40));
    });

    testWidgets('marked relative stays under a later absolute sibling', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(className: 'relative w-10 h-10 bg-[#00ff00]'),
          WDiv(className: 'absolute inset-0 bg-[#0000ff]'),
        ]),
        _blue,
      );
    });

    testWidgets('with z-* is painted by it, wherever it stands', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: 'z-10 w-10 h-10 bg-[#00ff00]'),
          WDiv(className: _scrim),
        ]),
        _green,
      );
      expect(
        await _paint(tester, const [
          WDiv(className: 'z-10 w-10 h-10 bg-[#00ff00]'),
          WDiv(className: '$_scrim z-20'),
        ]),
        _red,
      );
    });

    testWidgets('an absolute sibling with a negative z-* goes under the flow', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: 'w-10 h-10 bg-[#00ff00]'),
          WDiv(className: '$_scrim z-[-1]'),
        ]),
        _green,
      );
    });

    testWidgets('absolute siblings are painted by their z-*', (tester) async {
      expect(
        await _paint(tester, const [
          SizedBox(width: 40, height: 40),
          WDiv(className: 'absolute inset-0 bg-[#0000ff] z-20'),
          WDiv(className: '$_scrim z-10'),
        ]),
        _blue,
      );
    });

    testWidgets('the z-* of an absolute sibling can come from its style', (
      tester,
    ) async {
      const WindStyle style = WindStyle(zIndex: 50);
      for (final Widget child in const [
        WDiv(className: 'absolute inset-0 bg-[#00ff00]', style: style),
        WText(' ', className: 'absolute inset-0 bg-[#00ff00]', style: style),
      ]) {
        expect(
          await _paint(tester, [
            const WDiv(className: 'w-10 h-10'),
            child,
            const WDiv(className: '$_scrim z-10'),
          ]),
          _green,
        );
      }

      // A class of its own decides before the style, as in the child's build.
      expect(
        await _paint(tester, const [
          WDiv(className: 'w-10 h-10'),
          WDiv(className: 'absolute inset-0 z-0 bg-[#00ff00]', style: style),
          WDiv(className: '$_scrim z-10'),
        ]),
        _red,
      );
    });

    testWidgets('an alias and the style argument count too', (tester) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(className: 'copy w-10 h-10 bg-[#00ff00]'),
        ], theme: WindThemeData(aliases: const {'copy': 'relative'})),
        _green,
      );
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(
            className: 'w-10 h-10 bg-[#00ff00]',
            style: WindStyle(positionType: WindPositionType.relative),
          ),
        ]),
        _green,
      );
    });

    for (final String layout in [
      'relative flex flex-row w-40',
      'relative flex flex-col w-40',
      'relative flex flex-col items-start w-40',
      'relative wrap w-40',
      'relative grid grid-cols-2 w-40',
      'relative grid grid-cols-2 items-stretch w-40',
      'relative flex flex-row overflow-hidden w-40',
    ]) {
      testWidgets('is painted over the scrim in "$layout"', (tester) async {
        expect(
          await _paint(tester, className: layout, const [
            WDiv(className: _scrim),
            WDiv(className: 'relative w-10 h-10 bg-[#00ff00]'),
            SizedBox(width: 40, height: 40),
          ]),
          _green,
        );
      });
    }

    testWidgets('keeps its flex-1 share', (tester) async {
      await _paint(tester, className: 'relative flex flex-row w-40', const [
        WDiv(className: _scrim),
        WDiv(className: 'relative flex-1 h-10 bg-[#00ff00]'),
        SizedBox(width: 40, height: 40),
      ]);

      expect(await _colorAt(tester, const Offset(110, 10)), _green);
      expect(await _colorAt(tester, const Offset(130, 10)), _red);
    });

    testWidgets('may be a WText, a WButton, a WCard or a component', (
      tester,
    ) async {
      for (final Widget child in [
        const WText('', className: 'relative w-10 h-10 bg-[#00ff00]'),
        WButton(
          onTap: () {},
          className: 'relative w-10 h-10 bg-[#00ff00]',
          child: const SizedBox(),
        ),
        const WCard(
          className: 'relative w-10 h-10 bg-[#00ff00]',
          child: SizedBox(),
        ),
        const _Copy(),
      ]) {
        expect(
          await _paint(tester, [const WDiv(className: _scrim), child]),
          _green,
          reason: '${child.runtimeType}',
        );
      }
    });

    testWidgets('a component that rebuilds to the same child keeps its place', (
      tester,
    ) async {
      for (int build = 0; build < 2; build++) {
        expect(
          await _paint(tester, [
            const WDiv(className: _scrim),
            _Copy(revision: build),
            const WDiv(className: 'absolute top-0 right-0 w-2 h-2'),
          ]),
          _green,
        );
      }
    });

    testWidgets('may be one constant listed twice', (tester) async {
      const Widget row = WDiv(className: 'relative w-10 h-10 bg-[#00ff00]');

      expect(
        await _paint(tester, const [row, WDiv(className: _scrim), row]),
        _red,
      );
      expect(await _colorAt(tester, const Offset(20, 50)), _green);
    });

    testWidgets('may be one constant listed twice, one of them mounted later', (
      tester,
    ) async {
      const Widget row = WDiv(className: 'relative w-10 h-10 bg-[#00ff00]');
      const Widget scrim = WDiv(className: _scrim);
      const String box = 'relative flex flex-col';

      // The row that is there stays the last one, so the first is mounted
      // after it.
      await _paint(tester, const [WText('First'), scrim, row], className: box);

      expect(
        await _paint(tester, const [row, scrim, row], className: box),
        _red,
      );
      expect(await _colorAt(tester, const Offset(20, 50)), _green);
    });

    testWidgets('may be one constant listed twice, one of them lifted', (
      tester,
    ) async {
      const Widget row = WDiv(
        className: 'hover:relative w-10 h-10 bg-[#00ff00]',
      );
      await _paint(tester, const [
        row,
        WDiv(className: 'absolute top-0 left-0 w-5 h-20 bg-[#ff0000]'),
        row,
      ]);
      const Offset onScrim = Offset(10, 60);
      expect(await _colorAt(tester, onScrim), _red);

      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(30, 60));
      await tester.pumpAndSettle();

      expect(await _colorAt(tester, onScrim), _green);
    });

    testWidgets('is faded by its own opacity, not lifted out of it', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(className: 'relative opacity-0 w-10 h-10 bg-[#00ff00]'),
        ]),
        _red,
      );
    });
  });

  group('boxes in boxes', () {
    testWidgets('each relative box orders its own children', (tester) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(
            className: 'relative',
            children: [
              WDiv(className: 'absolute inset-0 bg-[#0000ff] z-50'),
              WDiv(className: 'relative w-10 h-10 bg-[#ff00ff]'),
            ],
          ),
        ]),
        _blue,
      );
      // The z-50 of the inner box does not reach over the outer sibling.
      expect(
        await _paint(tester, const [
          WDiv(
            className: 'relative',
            children: [WDiv(className: 'z-50 w-10 h-10 bg-[#ff00ff]')],
          ),
          WDiv(className: '$_scrim z-10'),
        ]),
        _red,
      );
    });

    testWidgets('a box in a plain child of the box is not lifted', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: _scrim),
          WDiv(child: WDiv(className: 'relative w-10 h-10 bg-[#00ff00]')),
        ]),
        _red,
      );
    });

    testWidgets('overflow-hidden still clips a lifted child', (tester) async {
      await _paint(
        tester,
        className: 'relative overflow-hidden w-20 h-5',
        const [
          WDiv(className: _scrim),
          WDiv(className: 'relative w-10 h-10 bg-[#00ff00]'),
        ],
      );

      expect(tester.getSize(find.byKey(_box)), const Size(80, 20));
      expect(await _colorAt(tester, const Offset(20, 10)), _green);
    });
  });

  group('hit testing follows the paint order', () {
    Future<String?> tapped(
      WidgetTester tester,
      Widget Function(void Function(String) tap) build,
    ) async {
      String? hit;
      await tester.pumpWidget(
        wrapWithTheme(build((String name) => hit = name)),
      );
      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 400));

      return hit;
    }

    Widget box(String name, String className, void Function(String) tap) {
      return WDiv(
        className: className,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => tap(name),
          child: const SizedBox(width: 40, height: 40),
        ),
      );
    }

    for (final (String copy, String winner) in [
      ('w-10', 'scrim'),
      ('relative', 'copy'),
      ('z-10', 'copy'),
      ('z-[-1]', 'scrim'),
      // The anchor a `hover:` class adds is around the copy, not under it.
      ('relative hover:opacity-50', 'copy'),
    ]) {
      testWidgets('"$copy" gives the tap to the $winner', (tester) async {
        expect(
          await tapped(
            tester,
            (tap) => WDiv(
              className: 'relative',
              children: [
                box('scrim', 'absolute inset-0', tap),
                box('copy', copy, tap),
              ],
            ),
          ),
          winner,
        );
      });
    }

    testWidgets('a lifted child is hit once', (tester) async {
      int downs = 0;
      await tester.pumpWidget(
        wrapWithTheme(
          WDiv(
            className: 'relative',
            children: [
              const WDiv(className: 'absolute inset-0'),
              WDiv(
                className: 'relative hover:opacity-50',
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => downs++,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(const Offset(20, 20));

      expect(downs, 1);
    });

    testWidgets('a WButton over a scrim takes its own tap', (tester) async {
      expect(
        await tapped(
          tester,
          (tap) => WDiv(
            className: 'relative',
            children: [
              box('scrim', 'absolute inset-0', tap),
              WButton(
                onTap: () => tap('button'),
                className: 'relative w-10 h-10',
                child: const SizedBox(),
              ),
            ],
          ),
        ),
        'button',
      );
    });
  });

  group('semantics follow the paint order', () {
    Widget tappable(String name, String className, List<String> taps) => WDiv(
      className: className,
      child: Semantics(
        container: true,
        label: name,
        onTap: () => taps.add(name),
        child: const SizedBox(width: 40, height: 40),
      ),
    );

    testWidgets('a label that changes in a lifted child is announced once', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final ValueNotifier<String> label = ValueNotifier('before');
        addTearDown(label.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WDiv(
              className: 'relative',
              children: [
                const WDiv(className: 'absolute inset-0'),
                const WText('plain'),
                WDiv(
                  className: 'relative',
                  child: ValueListenableBuilder<String>(
                    valueListenable: label,
                    builder: (_, String value, _) => Semantics(
                      container: true,
                      label: value,
                      child: const SizedBox(width: 40, height: 40),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        expect(find.semantics.byLabel('before'), findsOne);

        label.value = 'after';
        await tester.pump();

        expect(find.semantics.byLabel('before'), findsNothing);
        expect(find.semantics.byLabel('after'), findsOne);
        expect(find.semantics.byLabel(RegExp('plain')), findsOne);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('a z-* that changes moves the child in the tree', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      try {
        final List<String> taps = [];
        final double ratio = tester.view.devicePixelRatio;
        Future<String> top(String copy) async {
          await tester.pumpWidget(
            wrapWithTheme(
              WDiv(
                className: 'relative',
                children: [
                  tappable('scrim', 'absolute inset-0', taps),
                  tappable('copy', copy, taps),
                ],
              ),
            ),
          );
          taps.clear();
          tester.binding.renderViews.first.owner!.semanticsOwner!
              .performActionAt(
                const Offset(20, 20) * ratio,
                SemanticsAction.tap,
              );

          return taps.single;
        }

        expect(await top('w-10'), 'scrim');
        expect(await top('relative'), 'copy');
        expect(await top('z-[-1]'), 'scrim');
        expect(await top('z-10'), 'copy');
        expect(await top('z-auto'), 'scrim');
      } finally {
        semantics.dispose();
      }
    });
  });

  group('state', () {
    testWidgets('a state class that changes the order keeps every child', (
      tester,
    ) async {
      Widget page({required bool raised}) => wrapWithTheme(
        WDiv(
          className: 'relative',
          children: [
            WDiv(
              className: 'absolute inset-0 bg-[#ff0000] raised:z-20',
              states: {if (raised) 'raised'},
              child: const _Probe(),
            ),
            WDiv(
              className: 'relative w-10 h-10 bg-[#00ff00] raised:z-10',
              states: {if (raised) 'raised'},
              child: const _Probe(),
            ),
            const WDiv(
              className: 'absolute top-0 right-0 w-1 h-1',
              child: _Probe(),
            ),
          ],
        ),
      );

      await tester.pumpWidget(page(raised: false));
      final List<State> before = tester.stateList(find.byType(_Probe)).toList();
      expect(await _colorAt(tester, const Offset(20, 10)), _green);

      await tester.pumpWidget(page(raised: true));

      expect(await _colorAt(tester, const Offset(20, 10)), _red);
      expect(tester.stateList(find.byType(_Probe)), before);
    });

    testWidgets('a z-* that comes with a new sibling keeps the others', (
      tester,
    ) async {
      Widget page({required bool loading}) => wrapWithTheme(
        WDiv(
          className: 'relative',
          children: [
            const WDiv(className: 'w-10 h-10', child: _Probe()),
            const WDiv(className: 'absolute inset-0', child: _Probe()),
            if (loading) const WDiv(className: '$_scrim z-10'),
          ],
        ),
      );

      await tester.pumpWidget(page(loading: false));
      final List<State> before = tester.stateList(find.byType(_Probe)).toList();

      await tester.pumpWidget(page(loading: true));

      expect(tester.stateList(find.byType(_Probe)), before);
      expect(await _colorAt(tester, const Offset(20, 10)), _red);
    });

    testWidgets('keyed children keep their state when they swap places', (
      tester,
    ) async {
      const Widget scrim = WDiv(
        key: ValueKey('scrim'),
        className: _scrim,
        child: _Probe(),
      );
      const Widget copy = WDiv(
        key: ValueKey('copy'),
        className: 'relative w-10 h-10 bg-[#00ff00]',
        child: _Probe(),
      );
      State probe(String key) => tester.state(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(_Probe),
        ),
      );

      expect(await _paint(tester, const [scrim, copy]), _green);
      final State scrimState = probe('scrim');
      final State copyState = probe('copy');

      expect(await _paint(tester, const [copy, scrim]), _red);
      expect(probe('scrim'), same(scrimState));
      expect(probe('copy'), same(copyState));
    });

    testWidgets('hover:z-* raises a child while the pointer is on it', (
      tester,
    ) async {
      expect(
        await _paint(tester, const [
          WDiv(className: 'hover:z-10 w-10 h-10 bg-[#00ff00]'),
          WDiv(className: 'absolute top-0 left-0 w-10 h-5 bg-[#ff0000]'),
        ]),
        _red,
      );

      final TestGesture gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: const Offset(300, 300));
      await gesture.moveTo(const Offset(20, 30));
      await tester.pumpAndSettle();
      expect(await _colorAt(tester, const Offset(20, 10)), _green);

      await gesture.moveTo(const Offset(300, 300));
      await tester.pumpAndSettle();
      expect(await _colorAt(tester, const Offset(20, 10)), _red);
    });

    testWidgets('a repaint inside a lifted child is drawn', (tester) async {
      final ValueNotifier<Color> color = ValueNotifier(_green);
      addTearDown(color.dispose);
      await _paint(tester, [
        const WDiv(className: _scrim),
        WDiv(
          className: 'relative',
          child: ValueListenableBuilder<Color>(
            valueListenable: color,
            builder: (_, Color value, _) => ColoredBox(
              color: value,
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      ]);

      color.value = _blue;
      await tester.pump();

      expect(await _colorAt(tester, const Offset(20, 10)), _blue);
    });
  });
}

/// A caller's own component around a marked box.
class _Copy extends StatelessWidget {
  const _Copy({this.revision = 0});

  /// Makes a rebuild a new widget around the same constant box.
  final int revision;

  @override
  Widget build(BuildContext context) =>
      const WDiv(className: 'relative w-10 h-10 bg-[#00ff00]');
}

/// A child whose [State] identity shows whether its subtree was remounted.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
