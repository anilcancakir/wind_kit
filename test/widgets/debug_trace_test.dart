import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/wind_kit.dart';

/// The trace a className with `debug` prints: the wrappers and the core widget
/// it built, whatever each of them says about its values.
void main() {
  setUp(WindParser.clearCache);

  /// Pumps [child] and returns what it printed. A layout error is not the
  /// subject here, so one a sample causes is dropped.
  Future<String> traceOf(WidgetTester tester, Widget child) async {
    final StringBuffer printed = StringBuffer();
    final void Function(String?, {int? wrapWidth}) print = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) =>
        printed.writeln(message);
    try {
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (_, _) => WindTheme(
            data: WindThemeData(),
            child: Overlay(
              initialEntries: <OverlayEntry>[
                OverlayEntry(
                  builder: (_) => Align(
                    alignment: Alignment.topLeft,
                    child: SizedBox(width: 400, height: 400, child: child),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      debugPrint = print;
    }
    tester.takeException();

    return printed.toString();
  }

  const List<Widget> two = <Widget>[
    SizedBox(width: 10, height: 10),
    SizedBox(width: 10, height: 10),
  ];

  // className -> what the trace has to name.
  const Map<String, List<String>> single = <String, List<String>>{
    'text-red-500': ['DefaultTextStyle.merge', 'child: SizedBox'],
    'aspect-video': ['AspectRatio'],
    'opacity-50': ['Opacity('],
    'opacity-50 duration-300': ['AnimatedOpacity'],
    'cursor-pointer': ['MouseRegion'],
    'animate-spin': ['Animation('],
    'relative': ['Stack(relative, single child)'],
    'flex': ['Row(child: single item)'],
    'flex flex-col': ['Column(child: single item)'],
    'p-4 m-2': ['Padding(', 'Padding (Margin)('],
    'p-[10%]': ['LayoutBuilder('],
    'mx-auto w-10': ['horizontal center (mx-auto)'],
    'bg-red-500 rounded-lg overflow-hidden border': ['ClipRRect'],
    'bg-red-500 duration-300': ['AnimatedContainer', 'duration: 300ms'],
    'ring-2 p-2': ['DecoratedBox (Ring)'],
    'w-10 h-10': ['SizedBox(', 'width: 40.0, height: 40.0'],
    'overflow-x-auto': ['SingleChildScrollView', 'horizontal'],
    'overflow-y-auto': ['SingleChildScrollView', 'vertical'],
    'overflow-auto': ['both (nested)'],
    'overflow-hidden': ['ClipRRect'],
    'overflow-hidden p-4 w-10 h-10 ring-2': ['DecoratedBox (Ring)'],
    'backdrop-blur-md': ['BackdropFilter'],
    'w-full': ['w-full (no LayoutBuilder)'],
    'w-1/2': ['w-fraction'],
    'w-1/2 max-w-[100px]': ['WindFractionShareBox', 'then its limits'],
    'h-full': ['WindFullHeightBox', 'h-full'],
    'h-1/2': ['h-fraction'],
    'w-full h-full': ['w+h-full'],
    'w-1/2 h-1/2': ['w+h fraction'],
    'min-h-[20px]': ['ConstrainedBox'],
    'grayscale': ['WindGrayscale'],
    'scale-110': ['AnimatedScale'],
    'shadow-lg': ['DecoratedBox'],
  };
  single.forEach((String className, List<String> named) {
    testWidgets('WDiv "$className"', (WidgetTester tester) async {
      final String trace = await traceOf(
        tester,
        WDiv(
          className: '$className debug',
          child: const SizedBox(width: 10, height: 10),
        ),
      );

      for (final String name in named) {
        expect(trace, contains(name));
      }
    });
  });

  const Map<String, String> several = <String, String>{
    'flex': 'Row(children: [2 items])',
    'flex flex-col': 'Column(children: [2 items])',
    'grid grid-cols-2': 'cols: 2, children: [2]',
    'grid grid-cols-2 items-stretch': 'cols: 2, children: [2]',
    'grid grid-cols-2 items-start': 'cols: 2, children: [2]',
    'wrap': 'Wrap(children: [2])',
    '': 'Column(children: [2])',
    'relative': 'Stack(relative, 2 normal + 0 absolute)',
  };
  several.forEach((String className, String core) {
    testWidgets('WDiv "$className" over two', (WidgetTester tester) async {
      final String trace = await traceOf(
        tester,
        WDiv(className: '$className debug', children: two),
      );

      expect(trace, contains(core));
    });
  });

  testWidgets('WDiv over a list of one names the child', (tester) async {
    final String trace = await traceOf(
      tester,
      WDiv(className: 'debug', children: const <Widget>[SizedBox(width: 10)]),
    );

    expect(trace, contains('child: SizedBox'));
  });

  testWidgets('WDiv with a label', (WidgetTester tester) async {
    final String trace = await traceOf(
      tester,
      const WDiv(
        className: 'debug',
        semanticLabel: 'Cover',
        child: SizedBox(width: 10),
      ),
    );

    expect(trace, contains('label: Cover'));
  });

  testWidgets('w-full inside a horizontal scroll', (WidgetTester tester) async {
    final String trace = await traceOf(
      tester,
      const WDiv(
        className: 'overflow-x-auto',
        child: WDiv(className: 'w-full debug', child: SizedBox(width: 10)),
      ),
    );

    expect(trace, contains('w-full in horizontal scroll'));
  });

  testWidgets('a place of its own in a row', (tester) async {
    final String trace = await traceOf(
      tester,
      const WDiv(
        className: 'flex h-20',
        children: <Widget>[
          WDiv(className: 'self-end debug', child: SizedBox(width: 10)),
        ],
      ),
    );

    expect(trace, anyOf(contains('Align('), contains('WindSelfAlign(')));
  });

  testWidgets('both sizes full inside a horizontal scroll', (tester) async {
    final String trace = await traceOf(
      tester,
      const WDiv(
        className: 'overflow-x-auto h-20',
        child: WDiv(
          className: 'w-full h-full debug',
          child: SizedBox(width: 10),
        ),
      ),
    );

    expect(trace, contains('w-full in horizontal scroll'));
  });

  const List<(String, Widget, String)> alone = <(String, Widget, String)>[
    (
      'a grid that scrolls sideways',
      WDiv(className: 'grid grid-cols-2 overflow-x-auto debug', children: two),
      'Row-Grid(cols: 2',
    ),
    (
      'a silent box',
      WDiv(
        className: 'debug',
        excludeSemantics: true,
        child: SizedBox(width: 10),
      ),
      'ExcludeSemantics',
    ),
    ('a hidden box', WDiv(className: 'debug hidden'), 'Hidden (returning'),
    ('a hidden text', WText('A', className: 'debug hidden'), 'Hidden (return'),
  ];
  for (final (String name, Widget box, String named) in alone) {
    testWidgets(name, (WidgetTester tester) async {
      expect(await traceOf(tester, box), contains(named));
    });
  }

  /// What a tap on [label] prints.
  Future<String> tapTrace(WidgetTester tester, String label) async {
    final StringBuffer printed = StringBuffer();
    final void Function(String?, {int? wrapWidth}) print = debugPrint;
    debugPrint = (String? line, {int? wrapWidth}) => printed.writeln(line);
    try {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump();
    } finally {
      debugPrint = print;
    }

    return printed.toString();
  }

  testWidgets('WSelect and the menu it opens', (WidgetTester tester) async {
    final String trace = await traceOf(
      tester,
      WSelect<int>(
        value: 1,
        options: const <SelectOption<int>>[
          SelectOption<int>(value: 1, label: 'One'),
        ],
        onChange: (_) {},
        className: 'debug',
        menuClassName: 'debug',
      ),
    );

    expect(trace, contains('WSelect (Trigger)'));
    expect(await tapTrace(tester, 'One'), contains('WSelect (Menu)'));
  });

  testWidgets('the content a WPopover opens', (WidgetTester tester) async {
    await traceOf(
      tester,
      WPopover(
        className: 'debug',
        triggerBuilder: (_, _, _) => const WText('More'),
        contentBuilder: (_, _) => const WText('Content'),
      ),
    );

    expect(await tapTrace(tester, 'More'), contains('WPopover (Overlay)'));
  });

  const Map<String, List<String>> texts = <String, List<String>>{
    'p-4 m-2': ["Text('Hello')", 'Padding(', 'Padding (Margin)('],
    'bg-red-500 w-10': ['Container('],
    'w-1/2': ['WindFractionWidthBox'],
    'p-[10%]': ['LayoutBuilder('],
  };
  texts.forEach((String className, List<String> named) {
    testWidgets('WText "$className"', (WidgetTester tester) async {
      final String trace = await traceOf(
        tester,
        WText('Hello', className: '$className debug'),
      );

      for (final String name in named) {
        expect(trace, contains(name));
      }
    });
  });

  testWidgets('a selectable WText', (WidgetTester tester) async {
    final String trace = await traceOf(
      tester,
      const WText('Hello', className: 'debug', selectable: true),
    );

    expect(trace, contains("SelectableText('Hello')"));
  });

  testWidgets('a place in the paint order of the box above', (tester) async {
    final String trace = await traceOf(
      tester,
      const WDiv(
        className: 'relative',
        children: <Widget>[
          WDiv(className: 'z-10 debug', child: SizedBox(width: 10)),
          WText('Hello', className: 'z-20 debug'),
        ],
      ),
    );

    expect(trace, contains('zIndex: 10'));
    expect(trace, contains('zIndex: 20'));
  });

  final Map<String, (Widget, String)> widgets = <String, (Widget, String)>{
    'WIcon': (
      const WIcon(
        IconData(0xe047, fontFamily: 'MaterialIcons'),
        className: 'opacity-50 animate-spin debug',
      ),
      'Icon(icon:',
    ),
    'WSvg': (
      const WSvg.string(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"/>',
        className: 'opacity-50 debug',
      ),
      'SvgPicture(string)',
    ),
    'WImage': (
      const WImage(
        src: 'asset://missing.png',
        className: 'w-10 h-10 rounded-lg debug',
      ),
      'Image.asset',
    ),
    'WBadge': (const WBadge('New', className: 'debug'), 'WDiv -> WText'),
    'WCheckbox': (
      WCheckbox(value: true, onChanged: (_) {}, className: 'debug'),
      'WAnchor -> WDiv',
    ),
    'WSwitch': (
      WSwitch(value: true, onChanged: (_) {}, className: 'debug'),
      'WDiv (thumb)',
    ),
    'WRadio': (
      WRadio<int>(
        value: 1,
        groupValue: 1,
        onChanged: (_) {},
        className: 'debug',
      ),
      'WDiv (indicator)',
    ),
    'WTabs': (
      WTabs(
        tabs: const <String>['One', 'Two'],
        selectedIndex: 0,
        panelBuilder: (_) => const SizedBox(),
        panelClassName: 'debug',
      ),
      'WDiv(list) + WDiv(panel)',
    ),
    'WInput': (const WInput(className: 'debug'), 'EditableText'),
  };
  widgets.forEach((String name, (Widget, String) sample) {
    testWidgets(name, (WidgetTester tester) async {
      expect(await traceOf(tester, sample.$1), contains(sample.$2));
    });
  });
}
