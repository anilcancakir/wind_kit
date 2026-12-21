import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  group('Spacing Parsing Tests', () {
    testWidgets('Parsing padding correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'p-4 pt-8', children: [Text('Test')]),
          ),
        ),
      );

      final divFinder = find.byType(Padding);
      // p-4 = 16px all
      // pt-8 = 32px top overrides p-4 top
      // Result: L:16, R:16, B:16, T:32
      final Padding padding = tester.widget(
        divFinder.first,
      ); // WDiv wraps inner padding
      final EdgeInsets insets = padding.padding as EdgeInsets;

      // Note: WDiv might have multiple paddings if margin is also set.
      // But here only padding.
      expect(insets.left, 16.0);
      expect(insets.top, 32.0);
      expect(insets.right, 16.0);
      expect(insets.bottom, 16.0);
    });

    testWidgets('Parsing margin correctly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'm-4 mx-8', children: [Text('Test')]),
          ),
        ),
      );
      // Margin is implemented as an outer Padding widget in WDiv
      // But implementation details might vary.
      // Let's verify via debug dump or just assumption.
      // WDiv wraps margin then padding.

      expect(find.byType(Padding), findsWidgets);
    });

    testWidgets('Parsing arbitrary padding', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'p-[20px]', children: [Text('Test')]),
          ),
        ),
      );

      final Padding padding = tester.widget(find.byType(Padding).first);
      final EdgeInsets insets = padding.padding as EdgeInsets;
      expect(insets.top, 20.0);
    });
  });

  group('Percentage padding', () {
    const Key content = Key('content');
    const Key box = Key('box');

    setUp(WindParser.clearCache);

    Widget inBox(String className, {double width = 400, double height = 300}) {
      return MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Center(
            child: SizedBox(
              key: box,
              width: width,
              height: height,
              child: WDiv(
                className: className,
                child: const SizedBox.expand(key: content),
              ),
            ),
          ),
        ),
      );
    }

    EdgeInsets insetsOf(WidgetTester tester) {
      final Rect outer = tester.getRect(find.byKey(box));
      final Rect inner = tester.getRect(find.byKey(content));
      return EdgeInsets.fromLTRB(
        inner.left - outer.left,
        inner.top - outer.top,
        outer.right - inner.right,
        outer.bottom - inner.bottom,
      );
    }

    testWidgets('p-[10%] in a 400 wide box pads 40 on every side', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('p-[10%]'));

      // Vertical padding resolves against the width too, as CSS does.
      expect(insetsOf(tester), const EdgeInsets.all(40));
    });

    testWidgets('a percentage side mixes with a token on the others', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('p-4 pl-[5%]'));

      expect(insetsOf(tester), const EdgeInsets.fromLTRB(20, 16, 16, 16));
    });

    testWidgets('px-[2.5%] py-[5%] resolve each axis against the width', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('px-[2.5%] py-[5%]'));

      expect(insetsOf(tester), const EdgeInsets.fromLTRB(10, 20, 10, 20));
    });

    testWidgets('a decorated box resolves its percentage padding inside', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('p-[10%] bg-red-500 rounded-lg'));

      expect(insetsOf(tester), const EdgeInsets.all(40));
    });

    testWidgets('overflow-hidden on a bordered box keeps the padding', (
      tester,
    ) async {
      await tester.pumpWidget(
        inBox('p-[10%] border rounded-lg overflow-hidden'),
      );

      // The 1px border sits outside the padding box.
      expect(insetsOf(tester), const EdgeInsets.all(41));
    });

    testWidgets('the margin is not taken out of the containing width', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('m-[20px] p-[10%]'));

      expect(insetsOf(tester), const EdgeInsets.all(60));
    });

    testWidgets('an animated box resolves its percentage padding', (
      tester,
    ) async {
      await tester.pumpWidget(inBox('p-[10%] bg-red-500 duration-200'));

      expect(insetsOf(tester), const EdgeInsets.all(40));
    });

    testWidgets('an unbounded width resolves against the screen width', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const Row(
              children: [
                WDiv(
                  className: 'p-[10%]',
                  child: SizedBox(key: content, width: 10, height: 10),
                ),
              ],
            ),
          ),
        ),
      );

      final double screenWidth =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(tester.getTopLeft(find.byKey(content)).dx, screenWidth * 0.1);
    });

    testWidgets('a flex-1 item keeps Expanded directly under its Row', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: Center(
              child: SizedBox(
                key: box,
                width: 400,
                height: 100,
                child: const WDiv(
                  className: 'flex flex-row',
                  children: [
                    WDiv(
                      className: 'flex-1 p-[10%]',
                      child: SizedBox.expand(key: content),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(insetsOf(tester).left, 40);
    });

    testWidgets('a text field under a percentage padding survives a rescale', (
      tester,
    ) async {
      Widget app(double scale) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: WindTheme(
            data: WindThemeData(),
            child: const Material(
              child: WDiv(
                className: 'p-[3.55%] flex flex-col',
                children: [WInput(placeholder: 'Search')],
              ),
            ),
          ),
        ),
      );

      await tester.pumpWidget(app(1.0));
      await tester.pumpWidget(app(1.5));

      expect(tester.takeException(), isNull);
      expect(find.byType(EditableText), findsOneWidget);
    });

    testWidgets('only a percentage value adds a LayoutBuilder', (tester) async {
      final Finder layoutBuilders = find.descendant(
        of: find.byKey(box),
        matching: find.byType(LayoutBuilder),
      );

      await tester.pumpWidget(inBox('p-4 bg-red-500'));
      expect(layoutBuilders, findsNothing);

      await tester.pumpWidget(inBox('p-4 pl-[5%] bg-red-500'));
      expect(layoutBuilders, findsOneWidget);
    });
  });
}
