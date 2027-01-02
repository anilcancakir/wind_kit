import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _box = ValueKey('box');
const Key _content = ValueKey('content');
const String _long = 'a line much longer than half of the parent, so it wraps';

/// [child] in the top left of a page, in a slot of [width] by [height].
Widget _page(
  Widget child, {
  double width = 300,
  double height = 200,
  double screenWidth = 800,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: Size(screenWidth, 600)),
    child: WindTheme(
      data: WindThemeData(syncWithSystem: false),
      child: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, height: height, child: child),
        ),
      ),
    ),
  ),
);

/// A column that leaves its children free to be any width up to its own.
Widget _column(Widget child) =>
    WDiv(className: 'flex flex-col items-start', children: [child]);

Size _sizeOf(WidgetTester tester, [Key key = _box]) =>
    tester.getSize(find.byKey(key));

/// A child whose [State] identity shows whether its subtree was remounted.
class _Probe extends StatefulWidget {
  const _Probe({super.key});

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 500, height: 50);
}

void main() {
  setUp(WindParser.clearCache);

  Widget limited(String className, {Widget? child}) => _column(
    WDiv(key: _box, className: className, child: child ?? const WText(_long)),
  );

  group('percentage width limits', () {
    testWidgets('max-w-[50%] wraps long content at half the parent', (
      tester,
    ) async {
      await tester.pumpWidget(_page(limited('max-w-[50%]')));

      expect(_sizeOf(tester).width, 150);
    });

    testWidgets('short content keeps its own width', (tester) async {
      await tester.pumpWidget(
        _page(limited('max-w-[50%]', child: const SizedBox(width: 40))),
      );

      expect(_sizeOf(tester).width, 40);
    });

    testWidgets('min-w-[50%] widens short content', (tester) async {
      await tester.pumpWidget(
        _page(limited('min-w-[50%]', child: const SizedBox(width: 40))),
      );

      expect(_sizeOf(tester).width, 150);
    });

    for (final (String className, double width) in [
      ('max-w-[100px] max-w-[50%]', 150),
      ('max-w-[50%] max-w-[100px]', 100),
      ('max-w-[50%] max-w-full', 300),
      ('min-w-[200px] max-w-[50%]', 200),
      ('min-w-[80%] max-w-[50%]', 240),
      ('min-w-[80%] max-w-[100px]', 240),
      ('w-full max-w-[50%]', 150),
      ('w-[200px] max-w-[50%]', 150),
      ('overflow-hidden max-w-[50%]', 150),
    ]) {
      testWidgets('"$className" resolves to $width', (tester) async {
        await tester.pumpWidget(_page(limited(className)));

        expect(_sizeOf(tester).width, width);
      });
    }

    for (final (String percent, String pixels) in [
      ('w-3/4 max-w-[50%]', 'w-3/4 max-w-[150px]'),
      ('w-1/2 min-w-[75%]', 'w-1/2 min-w-[225px]'),
      ('flex-1 max-w-[50%]', 'flex-1 max-w-[150px]'),
    ]) {
      testWidgets('"$percent" lays out as "$pixels"', (tester) async {
        await tester.pumpWidget(_page(limited(pixels)));
        final Size expected = _sizeOf(tester);

        await tester.pumpWidget(_page(limited(percent)));

        expect(_sizeOf(tester), expected);
      });
    }

    for (final (String flex, double width) in [
      ('flex-initial', 130),
      // `Expanded` hands the box its width, so no maximum cuts it.
      ('flex-1', 260),
    ]) {
      testWidgets('"$flex max-w-[50%]" in a row is $width', (tester) async {
        await tester.pumpWidget(
          _page(
            WDiv(
              className: 'flex flex-row',
              children: [
                WDiv(
                  key: _box,
                  className: '$flex max-w-[50%]',
                  child: const WText(_long),
                ),
                const SizedBox(width: 40, height: 10),
              ],
            ),
          ),
        );

        expect(_sizeOf(tester).width, width);
      });
    }

    testWidgets('an unbounded width takes the screen as its share', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              WDiv(
                key: _box,
                className: 'max-w-[50%]',
                child: SizedBox(width: 600, height: 10),
              ),
            ],
          ),
          width: 500,
        ),
      );

      expect(_sizeOf(tester).width, 400);
    });

    testWidgets('a hover or custom state brings the limit without a remount', (
      tester,
    ) async {
      Widget app(Set<String> states) => _page(
        _column(
          WDiv(
            key: _box,
            states: states,
            className: 'selected:max-w-[50%]',
            child: const _Probe(key: _content),
          ),
        ),
      );

      await tester.pumpWidget(app(const {}));
      final State before = tester.state(find.byKey(_content));

      await tester.pumpWidget(app(const {'selected'}));

      expect(_sizeOf(tester).width, 150);
      expect(tester.state(find.byKey(_content)), same(before));
    });

    for (final String className in [
      'md:max-w-[50%]',
      'w-full md:max-w-[50%]',
      'w-1/2 md:max-w-[25%]',
      'overflow-hidden md:max-w-[50%]',
      'duration-300 md:max-w-[50%]',
      'duration-300 bg-red-500 md:min-w-[50%]',
    ]) {
      testWidgets('"$className" keeps the child across the flip', (
        tester,
      ) async {
        Widget app(double screenWidth) => _page(
          _column(
            WDiv(
              key: _box,
              className: className,
              child: const _Probe(key: _content),
            ),
          ),
          screenWidth: screenWidth,
        );

        await tester.pumpWidget(app(600));
        await tester.pumpAndSettle();
        final State before = tester.state(find.byKey(_content));

        await tester.pumpWidget(app(1000));
        await tester.pumpAndSettle();

        expect(tester.state(find.byKey(_content)), same(before));
      });
    }

    testWidgets('a flex column child that starts from a min height centres', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(
          const WDiv(
            key: _box,
            className: 'flex flex-col justify-center min-h-[50%]',
            child: SizedBox(key: _content, width: 10, height: 10),
          ),
          height: 200,
        ),
      );

      expect(
        tester.getCenter(find.byKey(_content)).dy,
        tester.getCenter(find.byKey(_box)).dy,
      );
    });
  });

  group('percentage height limits', () {
    testWidgets('max-h and min-h are shares of a bounded height', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(
          const Align(
            alignment: Alignment.topLeft,
            child: WDiv(
              key: _box,
              className: 'max-h-[50%]',
              child: SizedBox(width: 10, height: 500),
            ),
          ),
        ),
      );
      expect(_sizeOf(tester).height, 100);

      await tester.pumpWidget(
        _page(
          const Align(
            alignment: Alignment.topLeft,
            child: WDiv(
              key: _box,
              className: 'min-h-[50%]',
              child: SizedBox(width: 10, height: 10),
            ),
          ),
        ),
      );
      expect(_sizeOf(tester).height, 100);
    });

    testWidgets('a scrolled box reads its maximum as its size', (tester) async {
      await tester.pumpWidget(
        _page(
          const Align(
            alignment: Alignment.topLeft,
            child: WDiv(
              key: _box,
              className: 'overflow-y-auto max-h-[50%]',
              child: SizedBox(width: 10, height: 500),
            ),
          ),
        ),
      );

      expect(_sizeOf(tester).height, 100);
    });

    testWidgets('an unbounded height leaves the limit out', (tester) async {
      await tester.pumpWidget(
        _page(
          const SingleChildScrollView(
            child: Column(
              children: [
                WDiv(
                  key: _box,
                  className: 'max-h-[50%] min-h-[50%]',
                  child: SizedBox(width: 10, height: 30),
                ),
              ],
            ),
          ),
        ),
      );

      expect(_sizeOf(tester).height, 30);
    });
  });

  group('only a min or max percentage adds a LayoutBuilder', () {
    for (final (String className, int count) in [
      ('w-[50%] h-[50%]', 0),
      ('max-w-[200px]', 0),
      ('max-w-[0%]', 0),
      ('max-w-[50%]', 1),
      ('md:min-h-[50%]', 1),
      ('p-[5%] max-w-[50%]', 1),
    ]) {
      testWidgets('"$className" adds $count', (tester) async {
        await tester.pumpWidget(
          _page(
            Align(
              alignment: Alignment.topLeft,
              child: WDiv(
                key: _box,
                className: className,
                child: const SizedBox(width: 10, height: 10),
              ),
            ),
          ),
        );

        expect(
          find.descendant(
            of: find.byKey(_box),
            matching: find.byType(LayoutBuilder),
          ),
          findsNWidgets(count),
        );
      });
    }
  });

  group('percentage limits with a percentage padding', () {
    testWidgets('resolve together', (tester) async {
      await tester.pumpWidget(
        _page(
          limited('p-[10%] max-w-[50%]', child: const SizedBox(width: 500)),
        ),
      );

      expect(_sizeOf(tester).width, 150);
    });
  });

  group('WText', () {
    testWidgets('max-w-[50%] wraps at half and keeps short text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page(_column(const WText(_long, key: _box, className: 'max-w-[50%]'))),
      );
      expect(_sizeOf(tester).width, 150);

      await tester.pumpWidget(
        _page(_column(const WText('Hi', key: _box, className: 'max-w-[50%]'))),
      );
      expect(_sizeOf(tester).width, lessThan(100));
    });

    testWidgets('min-w-[50%] widens a short text', (tester) async {
      await tester.pumpWidget(
        _page(_column(const WText('Hi', key: _box, className: 'min-w-[50%]'))),
      );

      expect(_sizeOf(tester).width, 150);
    });

    testWidgets('a breakpoint flip keeps the text mounted', (tester) async {
      Widget app(double screenWidth) => _page(
        _column(
          const WText(
            _long,
            key: _box,
            selectable: true,
            className: 'md:max-w-[50%]',
          ),
        ),
        screenWidth: screenWidth,
      );

      await tester.pumpWidget(app(600));
      final State before = tester.state(find.byType(SelectableText));
      expect(_sizeOf(tester).width, 300);

      await tester.pumpWidget(app(1000));

      expect(_sizeOf(tester).width, 150);
      expect(tester.state(find.byType(SelectableText)), same(before));
    });
  });

  group('widgets that resolve no percentage limit', () {
    testWidgets('WButton keeps its pixel limit', (tester) async {
      await tester.pumpWidget(
        _page(
          _column(
            const WButton(
              key: _box,
              className: 'min-w-[200px] min-w-[50%]',
              child: WText('Go'),
            ),
          ),
        ),
      );

      expect(_sizeOf(tester).width, 200);
    });

    testWidgets('WInput keeps its pixel limit', (tester) async {
      await tester.pumpWidget(
        _page(
          _column(
            const WInput(key: _box, className: 'max-w-[100px] max-w-[50%]'),
          ),
        ),
      );

      expect(_sizeOf(tester).width, 100);
    });

    testWidgets('WPopover keeps its pixel limit on the panel', (tester) async {
      final PopoverController controller = PopoverController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _page(
          WPopover(
            controller: controller,
            className: 'max-w-[200px] max-w-[50%]',
            triggerBuilder: (_, _, _) => const WText('Open'),
            contentBuilder: (_, _) =>
                const SizedBox(key: _content, width: 500, height: 10),
          ),
        ),
      );

      controller.show();
      await tester.pumpAndSettle();

      expect(_sizeOf(tester, _content).width, 200);
    });

    testWidgets('WSelect keeps its menu height', (tester) async {
      await tester.pumpWidget(
        _page(
          WSelect<int>(
            options: [
              for (int i = 0; i < 20; i++)
                SelectOption(value: i, label: 'Option $i'),
            ],
            maxMenuHeight: 120,
            menuClassName: 'max-h-[50%]',
            onChange: (_) {},
          ),
          width: 300,
        ),
      );

      await tester.tap(find.byType(WSelect<int>));
      await tester.pumpAndSettle();

      expect(
        tester
            .widgetList<Container>(find.byType(Container))
            .map((Container c) => c.constraints?.maxHeight)
            .contains(120),
        isTrue,
      );
    });

    testWidgets('WImage keeps its pixel limit', (tester) async {
      await tester.pumpWidget(
        _page(
          _column(
            const WImage(
              key: _box,
              src: 'asset://missing.png',
              className: 'w-full h-10 max-w-[100px] max-w-[50%]',
              errorBuilder: _blank,
            ),
          ),
        ),
      );

      expect(_sizeOf(tester).width, 100);
    });
  });

  group('a percentage limit from style:', () {
    const WindStyle half = WindStyle(maxWidthFraction: .5);

    testWidgets('a pixel class taking it over keeps the child mounted', (
      tester,
    ) async {
      Widget at(Set<String> states) => _page(
        _column(
          WDiv(
            key: _box,
            style: half,
            className: 'selected:max-w-[100px]',
            states: states,
            child: const _Probe(key: _content),
          ),
        ),
      );

      await tester.pumpWidget(at(const {}));
      final State<StatefulWidget> mounted = tester.state(find.byKey(_content));
      expect(_sizeOf(tester).width, 150);

      await tester.pumpWidget(at(const {'selected'}));
      expect(tester.state(find.byKey(_content)), same(mounted));
      expect(_sizeOf(tester).width, 100);

      await tester.pumpWidget(at(const {}));
      expect(tester.state(find.byKey(_content)), same(mounted));
    });

    testWidgets('a pixel class taking it over keeps a WText mounted', (
      tester,
    ) async {
      Widget at(Set<String> states) => _page(
        _column(
          WText(
            _long,
            key: _box,
            style: half,
            className: 'selected:max-w-[100px]',
            states: states,
          ),
        ),
      );

      await tester.pumpWidget(at(const {}));
      final Element mounted = tester.element(find.byType(RichText).last);

      await tester.pumpWidget(at(const {'selected'}));

      expect(tester.element(find.byType(RichText).last), same(mounted));
      expect(_sizeOf(tester).width, 100);
    });
  });
}

Widget _blank(BuildContext context, Object error, StackTrace? stackTrace) =>
    const SizedBox.expand();
