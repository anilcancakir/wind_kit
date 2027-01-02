import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_fraction_width.dart';
import 'package:wind_kit/src/widgets/wind_full_height.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _box = ValueKey('box');
const Key _content = ValueKey('content');

/// [child] in the top left of a page on a screen [screenWidth] wide.
Widget _page(Widget child, {double screenWidth = 800}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: Size(screenWidth, 600)),
    child: WindTheme(
      data: WindThemeData(syncWithSystem: false),
      child: Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  ),
);

/// A 300 by 200 slot that leaves its child free to be any size up to its own.
Widget _loose(Widget child) => SizedBox(
  width: 300,
  height: 200,
  child: Align(alignment: Alignment.topLeft, child: child),
);

/// A 300 by 200 slot that states the exact size of its child.
Widget _tight(Widget child) => SizedBox(width: 300, height: 200, child: child);

Widget _div(String className, {Widget? child}) => WDiv(
  key: _box,
  className: className,
  child: child ?? const SizedBox(key: _content, width: 20, height: 20),
);

/// A child whose [State] identity shows whether its subtree was remounted.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);
}

void main() {
  setUp(WindParser.clearCache);

  group('a fraction and a limit on the width', () {
    const Map<String, double> widths = {
      'w-3/4 max-w-[150px]': 150,
      'w-1/2 min-w-[225px]': 225,
      'w-3/4 max-w-[50%]': 150,
      'w-1/4 min-w-[75%]': 225,
      'w-1/2 max-w-[200px]': 150,
      'w-1/2 min-w-[500px]': 300,
      'w-1/2 h-full min-w-[225px]': 225,
      'w-1/2 h-full max-w-[100px]': 100,
      'w-1/2 h-1/2 max-w-[100px]': 100,
      'w-1/2 max-w-[100px] overflow-hidden': 100,
      'w-full max-w-[150px]': 150,
    };

    for (final MapEntry<String, double> entry in widths.entries) {
      testWidgets('${entry.key} is ${entry.value} of 300', (tester) async {
        await tester.pumpWidget(_page(_loose(_div(entry.key))));

        expect(tester.getSize(find.byKey(_box)).width, entry.value);
        expect(tester.getSize(find.byKey(_content)).width, entry.value);
      });
    }
  });

  group('a fraction and a limit on the height', () {
    const Map<String, double> heights = {
      'h-3/4 max-h-[75px]': 75,
      'h-1/2 min-h-[150px]': 150,
      'h-3/4 max-h-[50%]': 100,
      'h-1/4 min-h-[75%]': 150,
      'w-1/2 h-3/4 max-h-[75px]': 75,
      'w-full h-1/2 min-h-[150px]': 150,
    };

    for (final MapEntry<String, double> entry in heights.entries) {
      testWidgets('${entry.key} is ${entry.value} of 200', (tester) async {
        await tester.pumpWidget(_page(_loose(_div(entry.key))));

        expect(tester.getSize(find.byKey(_content)).height, entry.value);
      });
    }
  });

  group('a fraction under a parent that states the size', () {
    testWidgets('w-1/2 takes its share and sits in the middle', (tester) async {
      await tester.pumpWidget(
        _page(
          _tight(_div('w-1/2', child: const SizedBox.expand(key: _content))),
        ),
      );

      expect(
        tester.getRect(find.byKey(_content)),
        const Rect.fromLTWH(75, 0, 150, 200),
      );
    });

    testWidgets('w-1/2 max-w-[100px] is cut and sits in the middle', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(
          _tight(
            _div(
              'w-1/2 max-w-[100px]',
              child: const SizedBox.expand(key: _content),
            ),
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_content)),
        const Rect.fromLTWH(100, 0, 100, 200),
      );
    });

    testWidgets('w-full max-w-[150px] keeps the parent width', (tester) async {
      await tester.pumpWidget(_page(_tight(_div('w-full max-w-[150px]'))));

      expect(tester.getSize(find.byKey(_box)).width, 300);
    });
  });

  testWidgets('a width no parent bounds keeps the minimum beside h-full', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(_loose(Row(children: [_div('w-1/2 h-full min-w-[225px]')]))),
    );

    expect(tester.getSize(find.byKey(_box)).width, 225);
  });

  testWidgets('h-full asks for a width within the limits of its share', (
    tester,
  ) async {
    for (final (String limit, double width) in const [
      ('min-w-[225px]', 225),
      ('max-w-[10px]', 10),
    ]) {
      await tester.pumpWidget(
        _page(_loose(IntrinsicWidth(child: _div('w-1/2 h-full $limit')))),
      );

      expect(tester.getSize(find.byKey(_box)).width, width, reason: limit);
      final RenderBox box = tester.renderObject(
        find.descendant(
          of: find.byKey(_box),
          matching: find.byType(WindFullHeightBox),
        ),
      );
      expect(box.getMinIntrinsicWidth(200), width, reason: limit);
    }
  });

  testWidgets('a share box with no child has no baseline', (tester) async {
    await tester.pumpWidget(
      _page(_loose(const WDiv(className: 'w-1/2 max-w-[100px]'))),
    );

    final RenderBox box = tester.renderObject(
      find.byType(WindFractionShareBox),
    );
    expect(
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic),
      isNull,
    );
  });

  testWidgets('a share that changes with the breakpoint lays out again', (
    tester,
  ) async {
    Widget at(double screenWidth) => _page(
      _loose(_div('w-1/2 h-1/2 md:w-3/4 md:h-3/4 max-w-[200px] max-h-[200px]')),
      screenWidth: screenWidth,
    );

    await tester.pumpWidget(at(500));
    expect(tester.getSize(find.byKey(_content)), const Size(150, 100));

    await tester.pumpWidget(at(900));
    expect(tester.getSize(find.byKey(_content)), const Size(200, 150));
  });

  testWidgets('the share box reports the baseline of its child', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(
        _loose(_div('w-1/2 max-w-[100px]', child: const WText('Baseline'))),
      ),
    );

    final RenderBox box = tester.renderObject(
      find.byType(WindFractionShareBox),
    );
    final RenderBox text = tester.renderObject(find.byType(RichText));
    expect(
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic),
      text.getDryBaseline(text.constraints, TextBaseline.alphabetic),
    );
  });

  testWidgets('the share box answers a dry layout as it lays out', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(_loose(_div('w-1/2 h-1/2 max-w-[100px] min-h-[150px]'))),
    );

    final RenderBox box = tester.renderObject(
      find.byType(WindFractionShareBox),
    );
    expect(box.getDryLayout(box.constraints), box.size);
    expect(box.size, const Size(100, 150));
    expect(
      box.getDryLayout(const BoxConstraints(maxWidth: 120, maxHeight: 400)),
      const Size(60, 200),
    );
    // Twice the 20px content on an axis, then the limits of that axis.
    expect(box.getMinIntrinsicWidth(double.infinity), 40);
    expect(box.getMaxIntrinsicWidth(double.infinity), 40);
    expect(box.getMinIntrinsicHeight(double.infinity), 150);
    expect(box.getMaxIntrinsicHeight(double.infinity), 150);
    expect(
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic),
      isNull,
    );
  });

  testWidgets('w-full max-w-[150px] mx-auto is centred', (tester) async {
    await tester.pumpWidget(
      _page(_tight(_div('w-full max-w-[150px] mx-auto'))),
    );

    final Rect content = tester.getRect(find.byKey(_content));
    expect((content.left, content.width), (75, 150));
  });

  testWidgets('a share keeps the padding inside it under a limit', (
    tester,
  ) async {
    await tester.pumpWidget(_page(_loose(_div('w-1/2 p-2 max-w-[100px]'))));

    expect(tester.getSize(find.byKey(_box)).width, 100);
    expect(tester.getSize(find.byKey(_content)).width, 84);
  });

  testWidgets('a width no parent bounds keeps its share of the maximum', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(Row(children: [_div('w-1/2 max-w-[150px]')])),
    );

    expect(tester.getSize(find.byKey(_box)).width, 75);
  });

  for (final String className in const [
    'w-3/4 md:max-w-[150px]',
    'w-3/4 p-2 md:max-w-[150px]',
    'w-3/4 bg-red-500 md:max-w-[150px]',
    'w-1/2 md:min-w-[225px]',
    'h-3/4 md:max-h-[75px]',
    'w-1/2 h-full md:min-w-[225px]',
  ]) {
    testWidgets('$className coming and going keeps the child mounted', (
      tester,
    ) async {
      Widget at(double screenWidth) => _page(
        _loose(_div(className, child: const _Probe())),
        screenWidth: screenWidth,
      );

      await tester.pumpWidget(at(500));
      final State<StatefulWidget> mounted = tester.state(find.byType(_Probe));

      await tester.pumpWidget(at(900));
      expect(tester.state(find.byType(_Probe)), same(mounted));

      await tester.pumpWidget(at(500));
      expect(tester.state(find.byType(_Probe)), same(mounted));
    });
  }
}
