import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// `flex-loose-N`: a loose flex share of weight N.
void main() {
  setUp(WindParser.clearCache);

  Widget wrapWithTheme(Widget child) {
    return MaterialApp(
      home: WindTheme(
        data: WindThemeData(),
        child: Scaffold(
          body: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    );
  }

  /// Pumps a 360px wide row of [children] and returns their widths, looked up
  /// by the keys `a`, `b`, `c` on the content.
  Future<double Function(String key)> row(
    WidgetTester tester,
    String className,
    List<Widget> children,
  ) async {
    await tester.pumpWidget(
      wrapWithTheme(
        SizedBox(
          width: 360,
          child: WDiv(className: 'flex $className', children: children),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    return (String key) => tester.getSize(find.byKey(Key(key))).width;
  }

  Widget box(String key, double width) =>
      SizedBox(key: Key(key), width: width, height: 10);

  group('flex-loose-N', () {
    testWidgets('a row leaves the wrapping of a WInput to the WInput', (
      tester,
    ) async {
      for (final String className in ['justify-between', 'overflow-hidden']) {
        for (final (String token, double expected) in [
          ('shrink', 180.0),
          ('flex-loose-2', 240.0),
          ('flex-1', 180.0),
        ]) {
          final width = await row(tester, className, [
            WInput(key: const Key('a'), className: token),
            WDiv(className: 'shrink', child: box('b', 1000)),
          ]);

          expect(width('a'), expected, reason: '$className, $token');
        }
      }
    });

    testWidgets('a row keeps a shrink-0 WInput at its own width', (
      tester,
    ) async {
      final width = await row(tester, 'overflow-hidden', [
        const WInput(key: Key('a'), className: 'w-[300px] shrink-0'),
        WDiv(child: box('b', 1000)),
      ]);

      expect(width('a'), 300);
      expect(width('b'), 60);
    });

    testWidgets('a shrink-0 WInput without a width still gets one', (
      tester,
    ) async {
      for (final String token in ['shrink-0', 'min-w-10 shrink-0']) {
        final width = await row(tester, 'justify-between', [
          WInput(key: const Key('a'), className: token),
          WDiv(child: box('b', 1000)),
        ]);

        expect(width('a'), 180, reason: token);
      }
    });

    testWidgets('a WInput follows the flex classes that are active now', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;

      for (final (String token, double screen, double expected) in [
        ('md:flex-1', 400, 180),
        ('md:flex-1', 900, 180),
        ('md:shrink', 400, 180),
        ('md:flex-loose-2', 400, 180),
        ('md:flex-loose-2', 900, 240),
        ('hover:shrink', 400, 180),
        ('shrink md:shrink-0', 400, 180),
        ('shrink md:shrink-0', 900, 180),
        ('flex-1 md:flex-none', 900, 180),
        ('w-[300px] md:shrink-0', 400, 180),
        ('w-[300px] md:shrink-0', 900, 300),
      ]) {
        for (final String className in ['justify-between', 'overflow-hidden']) {
          // An unprefixed grow claim turns the `justify-*` wrap off.
          if (className == 'justify-between' && token.startsWith('flex-1')) {
            continue;
          }
          tester.view.physicalSize = Size(screen, 600);
          final width = await row(tester, className, [
            WInput(key: const Key('a'), className: token),
            WDiv(className: 'shrink', child: box('b', 1000)),
          ]);

          expect(width('a'), expected, reason: '$className, $token, $screen');
        }
      }
    });

    testWidgets('a WInput keeps its State when focus brings the share', (
      tester,
    ) async {
      for (final String className in ['justify-between', 'overflow-hidden']) {
        final width = await row(tester, className, [
          WInput(key: Key('a $className'), className: 'focus:flex-loose-2'),
          WDiv(className: 'shrink', child: box('b', 1000)),
        ]);
        final Finder field = find.byType(EditableText);
        final State<StatefulWidget> state = tester.state(field);
        expect(width('a $className'), 180, reason: '$className, idle');

        await tester.tap(field);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(width('a $className'), 240, reason: '$className, focused');
        expect(tester.state(field), same(state));
      }
    });

    testWidgets('focus:flex-1 fills its share only while focused', (
      tester,
    ) async {
      final width = await row(tester, 'justify-between', [
        const WInput(key: Key('a'), className: 'focus:flex-1 max-w-[100px]'),
        WDiv(className: 'shrink', child: box('b', 1000)),
      ]);
      expect(width('a'), 100);

      await tester.tap(find.byType(EditableText));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widget<Flexible>(
              find
                  .ancestor(
                    of: find.byType(EditableText),
                    matching: find.byType(Flexible),
                  )
                  .last,
            )
            .fit,
        FlexFit.tight,
      );
    });

    testWidgets('it replaces an earlier tight share', (tester) async {
      final width = await row(tester, '', [
        WDiv(className: 'flex-1 flex-loose-5', child: box('a', 50)),
      ]);

      expect(width('a'), 50);
    });

    testWidgets('two loose shares split the row by weight at most', (
      tester,
    ) async {
      final width = await row(tester, '', [
        WDiv(className: 'grow-0 flex-loose-5', child: box('a', 1000)),
        WDiv(className: 'flex-loose-4', child: box('b', 1000)),
      ]);

      expect(width('a'), 200);
      expect(width('b'), 160);
    });

    testWidgets('a child smaller than its share stays smaller', (tester) async {
      final width = await row(tester, '', [
        WDiv(className: 'flex-loose-5', child: box('a', 50)),
        WDiv(className: 'flex-loose-4', child: box('b', 1000)),
      ]);

      expect(width('a'), 50);
      expect(width('b'), 160);
      expect(tester.getTopLeft(find.byKey(const Key('b'))).dx, 50);
    });

    testWidgets('a plain shrink and flex-auto keep a weight of 1', (
      tester,
    ) async {
      final width = await row(tester, '', [
        WDiv(className: 'flex-loose-2', child: box('a', 1000)),
        WDiv(className: 'shrink', child: box('b', 1000)),
        WDiv(className: 'flex-auto', child: box('c', 1000)),
      ]);

      expect(width('a'), 180);
      expect(width('b'), 90);
      expect(width('c'), 90);
    });

    testWidgets('it weighs against flex-1 and never claims growth', (
      tester,
    ) async {
      final width = await row(tester, 'justify-between', [
        WDiv(className: 'flex-1', child: box('a', 1000)),
        WDiv(className: 'flex-loose-2', child: box('b', 1000)),
      ]);

      expect(width('a'), 120);
      expect(width('b'), 240);
    });

    testWidgets('justify-* does not wrap it again and still wraps siblings', (
      tester,
    ) async {
      final width = await row(tester, 'justify-between', [
        WDiv(className: 'flex-loose-3', child: box('a', 1000)),
        WDiv(child: box('b', 1000)),
      ]);

      expect(width('a'), 270);
      expect(width('b'), 90, reason: 'the shrink wrap of a plain sibling');
    });

    testWidgets('justify-* spreads what loose shares leave', (tester) async {
      await row(tester, 'justify-between', [
        WDiv(className: 'flex-loose-5', child: box('a', 50)),
        WDiv(className: 'flex-loose-4', child: box('b', 60)),
      ]);

      expect(tester.getTopRight(find.byKey(const Key('b'))).dx, 360);
    });

    testWidgets('overflow-hidden does not wrap it again', (tester) async {
      final width = await row(tester, 'overflow-hidden', [
        WDiv(className: 'flex-loose-5', child: box('a', 1000)),
        WDiv(className: 'md:flex-loose-4', child: box('b', 1000)),
      ]);

      expect(width('a'), 200);
      expect(width('b'), 160);
    });

    testWidgets('a column shares its height by weight', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          const SizedBox(
            height: 90,
            child: WDiv(
              className: 'flex flex-col h-full',
              children: [
                WDiv(
                  className: 'flex-loose-5',
                  child: SizedBox(key: Key('a'), height: 500),
                ),
                WDiv(
                  className: 'flex-loose-4',
                  child: SizedBox(key: Key('b'), height: 500),
                ),
              ],
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const Key('a'))).height, 50);
      expect(tester.getSize(find.byKey(const Key('b'))).height, 40);
    });

    testWidgets('flex-loose-0 keeps the content size, like shrink-0', (
      tester,
    ) async {
      final width = await row(tester, 'justify-between', [
        WDiv(className: 'flex-loose-0', child: box('a', 300)),
        WDiv(child: box('b', 1000)),
      ]);

      expect(width('a'), 300);
      expect(width('b'), 60);
    });

    testWidgets('WText and WInput carry the weight', (tester) async {
      await row(tester, '', [
        WText('word ' * 80, key: const Key('a'), className: 'flex-loose-5'),
        const WInput(
          key: Key('b'),
          className: 'flex-loose-4 focus:flex-loose-2',
        ),
      ]);

      int flexOf(String key) => tester
          .widget<Flexible>(
            find
                .descendant(
                  of: find.byKey(Key(key)),
                  matching: find.byType(Flexible),
                )
                .first,
          )
          .flex;
      // The row puts a text's share around it; an input wraps itself.
      expect(
        tester
            .widget<Flexible>(
              find
                  .ancestor(
                    of: find.byKey(const Key('a')),
                    matching: find.byType(Flexible),
                  )
                  .first,
            )
            .flex,
        5,
      );
      expect(flexOf('b'), 4);

      await tester.tap(find.byKey(const Key('b')));
      await tester.pump();
      expect(flexOf('b'), 2);
    });
  });
}
