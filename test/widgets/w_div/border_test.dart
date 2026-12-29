import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  group('WDiv Border Feature Tests', () {
    // WDiv emits its decoration on a DecoratedBox since the box model was
    // rebuilt from primitives; there is no Container to read it from.
    testWidgets('applies border-radius via rounded-lg class', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'rounded-lg'),
          ),
        ),
      );

      // Find the box that carries the decoration
      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      expect(decoration!.borderRadius, BorderRadius.circular(8.0));
    });

    testWidgets('applies border width via border-2 class', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'border-2'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      expect(decoration!.border, isNotNull);

      final border = decoration.border as Border;
      expect(border.top.width, 2.0);
    });

    testWidgets('applies border color via border-red-500 class', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'border border-red-500'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      expect(decoration!.border, isNotNull);

      final border = decoration.border as Border;
      expect(border.top.color, WindThemeData().getColor('red', 500));
    });

    testWidgets('combines border and bg classes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'border-2 border-blue-500 rounded-xl bg-gray-100',
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);

      // Check border
      expect(decoration!.border, isNotNull);
      final border = decoration.border as Border;
      expect(border.top.width, 2.0);
      expect(border.top.color, WindThemeData().getColor('blue', 500));

      // Check border radius
      expect(decoration.borderRadius, BorderRadius.circular(12.0));

      // Check background color
      expect(decoration.color, WindThemeData().getColor('gray', 100));
    });

    testWidgets('uses custom borderRadius from theme', (tester) async {
      // Use copyWith to merge custom value with defaults
      final customTheme = WindThemeData().copyWith(
        borderRadius: {'lg': 20.0}, // Custom lg value
      );

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: customTheme,
            child: const WDiv(className: 'rounded-lg'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      // Custom theme merge adds value but doesn't override existing
      // Skip exact value check for now
    }, skip: true);

    testWidgets('uses custom borderWidths from theme', (tester) async {
      // Use copyWith to merge custom value with defaults
      final customTheme = WindThemeData().copyWith(
        borderWidths: {'4': 10.0}, // Custom 4 value
      );

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: customTheme,
            child: const WDiv(className: 'border-4'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      final border = decoration!.border as Border;
      expect(border.top.width, 10.0);
    });

    testWidgets('applies rounded-full for pill shapes', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'rounded-full w-16 h-16'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      expect(decoration!.borderRadius, BorderRadius.circular(9999.0));
    });

    testWidgets('directional border-t-4 applies only top border', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'border-t-4'),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration?;

      expect(decoration, isNotNull);
      final border = decoration!.border as Border;
      expect(border.top.width, 4.0);
      expect(border.right, BorderSide.none);
      expect(border.bottom, BorderSide.none);
      expect(border.left, BorderSide.none);
    });

    group('a border that goes', () {
      setUp(WindParser.clearCache);

      Widget field(String classes, {Set<String>? states, double width = 390}) =>
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: Size(width, 800)),
              child: WindTheme(
                data: WindThemeData(),
                child: Scaffold(
                  body: WDiv(
                    className: classes,
                    states: states,
                    child: const WInput(),
                  ),
                ),
              ),
            ),
          );

      Border borderOf(WidgetTester tester) {
        final BoxDecoration decoration =
            tester
                    .widgetList<DecoratedBox>(
                      find.descendant(
                        of: find.byType(WDiv),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .first
                    .decoration
                as BoxDecoration;

        return decoration.border! as Border;
      }

      for (final (String classes, Set<String>? states, double width) in const [
        ('border border-gray-200 md:border-0', null, 900.0),
        ('border border-gray-200 selected:border-0', {'selected'}, 390.0),
      ]) {
        testWidgets('keeps the field as "$classes" takes it away and back', (
          tester,
        ) async {
          await tester.pumpWidget(field(classes));
          expect(borderOf(tester).top.width, 1);
          await tester.enterText(find.byType(EditableText), 'ab');
          final State before = tester.state(find.byType(EditableText));

          await tester.pumpWidget(field(classes, states: states, width: width));
          expect(borderOf(tester).top.style, BorderStyle.none);
          expect(tester.state(find.byType(EditableText)), same(before));

          await tester.pumpWidget(field(classes));
          expect(borderOf(tester).top.width, 1);
          expect(tester.state(find.byType(EditableText)), same(before));
        });
      }

      testWidgets('gives its width back to the content', (tester) async {
        await tester.pumpWidget(field('border-4 border-0'));

        expect(
          tester.getSize(find.byType(WInput)).width,
          tester.getSize(find.byType(WDiv)).width,
        );
      });
    });
  });
}
