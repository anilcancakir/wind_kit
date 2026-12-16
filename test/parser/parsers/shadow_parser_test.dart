import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  group('Shadow Parsing Tests', () {
    setUp(WindParser.clearCache);

    // WDiv emits its decoration on a DecoratedBox since the box model was
    // rebuilt from primitives; there is no Container to read it from.

    testWidgets('renders shadow-sm', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-sm',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.length, 1);
      expect(decoration.boxShadow![0].blurRadius, 2);
    });

    testWidgets('renders shadow-none', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-none',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      // shadow-none carries no visual, so it wraps no shadow-bearing box.
      // The child renders and no decoration applies a box shadow. WDiv emits
      // decoration on a DecoratedBox since its box was rebuilt from
      // primitives, so that is the type scanned here.
      expect(find.text('Shadow'), findsOneWidget);
      for (final box in tester.widgetList<DecoratedBox>(
        find.byType(DecoratedBox),
      )) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow ?? const <BoxShadow>[], isEmpty);
        }
      }
    });

    testWidgets('renders shadow (default)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(className: 'shadow', children: [Text('Shadow')]),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.length, 2); // Default has 2 shadows
    });

    testWidgets('renders shadow-xl', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-xl',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.length, 2);
      expect(decoration.boxShadow![0].blurRadius, 25);
    });

    testWidgets('renders colored shadow (shadow-red-500)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-lg shadow-red-500',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      // shadow-lg has 2 shadows. Both should be tinted red.
      expect(
        decoration.boxShadow![0].color,
        const Color(0xffef4444).withValues(alpha: 0.1),
      );
    });

    testWidgets('renders colored shadow with opacity (shadow-red-500/50)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-lg shadow-red-500/50',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      // The modifier's alpha reaches both layers of shadow-lg, red-500 kept.
      for (final layer in decoration.boxShadow!) {
        expect(layer.color.a, closeTo(0.5, 0.01));
        expect(layer.color.r, closeTo(0.937, 0.01));
      }
    });

    testWidgets('renders arbitrary colored shadow (shadow-[#1da1f2])', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-lg shadow-[#1da1f2]',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(
        decoration.boxShadow![0].color,
        const Color(0xff1da1f2).withValues(alpha: 0.1),
      );
    });

    testWidgets('a translucent shadow color keeps its own alpha', (
      tester,
    ) async {
      // Tailwind's shadow-{color}/{opacity} sets the whole shadow color; an
      // alpha the class carries (an opacity modifier or an #AARRGGBB value)
      // must reach the shadow instead of the preset's own 0.1.
      Future<Color> shadowColorOf(String className) async {
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(),
              child: WDiv(className: className, children: const [Text('S')]),
            ),
          ),
        );
        final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
        return (box.decoration as BoxDecoration).boxShadow![0].color;
      }

      expect(
        await shadowColorOf('shadow-lg shadow-[#57000000]'),
        const Color(0x57000000),
      );
      // The four-digit form leads with alpha too: #8f00 is red at 0x88.
      expect(
        await shadowColorOf('shadow-lg shadow-[#8f00]'),
        const Color(0x88ff0000),
      );
      // /100 reads as opaque, so the preset's alpha stays.
      expect(
        (await shadowColorOf('shadow-lg shadow-black/100')).a,
        closeTo(0.1, 0.01),
      );
    });

    testWidgets('drops a five-digit arbitrary shadow color', (tester) async {
      // `{3,8}` used to take this through to int.parse and paint
      // Color(0x00012345), an invisible shadow rather than a dropped class.
      Color renderedShadowColor() {
        final box = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
        final decoration = box.decoration as BoxDecoration;
        return decoration.boxShadow![0].color;
      }

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-lg',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );
      final presetColor = renderedShadowColor();

      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(),
            child: const WDiv(
              className: 'shadow-lg shadow-[#12345]',
              children: [Text('Shadow')],
            ),
          ),
        ),
      );

      expect(renderedShadowColor(), presetColor);
    });
  });
}
