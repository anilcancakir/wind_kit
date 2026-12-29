import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// `hidden` on the widgets that draw one thing: it takes no room and paints
/// nothing, with a prefix too, as on `WText`.
const Key leaf = Key('leaf');

final MemoryImage pixel = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  ),
);

final Map<String, Widget Function(String classes)> leaves = {
  'WImage': (classes) => WImage(
    key: leaf,
    image: pixel,
    alt: 'picture',
    className: 'w-10 h-10 bg-red-500 rounded-lg $classes',
  ),
  'WIcon': (classes) => WIcon(
    Icons.add,
    key: leaf,
    semanticLabel: 'picture',
    className: 'text-4xl $classes',
  ),
  'WSvg': (classes) => WSvg.string(
    '<svg viewBox="0 0 4 4"><path d="M0 0h4v4H0z"/></svg>',
    key: leaf,
    semanticsLabel: 'picture',
    className: 'w-10 h-10 $classes',
  ),
  'WSpacer': (classes) => WSpacer(key: leaf, className: 'w-10 h-10 $classes'),
};

Future<void> pumpAt(WidgetTester tester, double width, Widget child) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

void main() {
  setUp(WindParser.clearCache);

  for (final MapEntry(key: name, value: build) in leaves.entries) {
    group(name, () {
      testWidgets('takes no room and paints nothing when hidden', (
        tester,
      ) async {
        await pumpAt(tester, 900, build('hidden'));

        expect(tester.getSize(find.byKey(leaf)), Size.zero);
        expect(
          find.descendant(
            of: find.byKey(leaf),
            matching: find.byType(RawImage),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(leaf),
            matching: find.byType(DecoratedBox),
          ),
          findsNothing,
        );
      });

      testWidgets('shows from md on for "hidden md:block"', (tester) async {
        await pumpAt(tester, 390, build('hidden md:block'));
        expect(tester.getSize(find.byKey(leaf)), Size.zero);

        await pumpAt(tester, 900, build('hidden md:block'));
        expect(tester.getSize(find.byKey(leaf)).width, greaterThan(0));
      });

      testWidgets('hides from md on for "md:hidden"', (tester) async {
        await pumpAt(tester, 390, build('md:hidden'));
        expect(tester.getSize(find.byKey(leaf)).width, greaterThan(0));

        await pumpAt(tester, 900, build('md:hidden'));
        expect(tester.getSize(find.byKey(leaf)), Size.zero);
      });

      testWidgets('leaves its share of a shrinking row when hidden', (
        tester,
      ) async {
        const Key text = Key('text');
        await pumpAt(
          tester,
          900,
          SizedBox(
            width: 200,
            child: WDiv(
              className: 'flex overflow-hidden',
              children: [
                build('hidden'),
                const WText(
                  'A label far too long for one narrow row of it',
                  key: text,
                ),
              ],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(text)).width, 200);
      });
    });
  }
}
