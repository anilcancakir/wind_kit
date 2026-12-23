import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const List<String> _fallback = ['Noto Sans', 'Emoji'];

void main() {
  setUp(WindParser.clearCache);

  /// [child] under a `DefaultTextStyle` with a face, a fallback and a size.
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(syncWithSystem: false),
        child: Scaffold(
          body: DefaultTextStyle.merge(
            style: const TextStyle(
              fontFamily: 'Inter',
              fontFamilyFallback: _fallback,
              fontSize: 30,
            ),
            child: Align(alignment: Alignment.topLeft, child: child),
          ),
        ),
      ),
    ),
  );

  EditableText fieldOf(WidgetTester tester) =>
      tester.widget(find.byType(EditableText));

  /// The style the text of [text] is painted with, after every inheritance.
  TextStyle paintedStyle(WidgetTester tester, String text) => tester
      .widget<RichText>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      )
      .text
      .style!;

  group('WInput with no family class', () {
    testWidgets('draws in the ambient family, as a WText does', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'flex flex-col',
          children: [
            WText('12', className: 'text-base'),
            WInput(value: '34', className: 'text-base'),
          ],
        ),
      );
      final EditableText field = fieldOf(tester);
      final TextStyle label = paintedStyle(tester, '12');

      expect(field.style.fontFamily, 'Inter');
      expect(field.style.fontFamily, label.fontFamily);
      expect(field.style.fontFamilyFallback, _fallback);
      expect(field.style.fontFamilyFallback, label.fontFamilyFallback);
      expect(field.strutStyle.fontFamily, 'Inter');
      expect(field.strutStyle.fontFamilyFallback, _fallback);
    });

    testWidgets('leaves the ambient size out', (tester) async {
      await pump(tester, const WInput(value: '34'));

      expect(fieldOf(tester).style.fontSize, isNull);
      expect(fieldOf(tester).strutStyle.fontSize, isNull);
    });

    testWidgets('gives the placeholder the same family and strut', (
      tester,
    ) async {
      await pump(
        tester,
        const WInput(placeholder: 'Name', className: 'text-base'),
      );
      final TextStyle hint = paintedStyle(tester, 'Name');
      final double empty = tester.getSize(find.byType(WInput)).height;

      expect(hint.fontFamily, 'Inter');
      expect(hint.fontFamilyFallback, _fallback);
      expect(
        tester.widget<Text>(find.text('Name')).strutStyle,
        fieldOf(tester).strutStyle,
      );

      await tester.enterText(find.byType(WInput), 'Ada');
      await tester.pump();

      expect(tester.getSize(find.byType(WInput)).height, empty);
    });

    testWidgets('follows a change of the ambient family', (tester) async {
      Widget app(String family) => MaterialApp(
        theme: ThemeData(fontFamily: family),
        home: WindTheme(
          data: WindThemeData(syncWithSystem: false),
          child: const Scaffold(body: WInput(value: '34')),
        ),
      );
      await tester.pumpWidget(app('Inter'));
      expect(fieldOf(tester).style.fontFamily, 'Inter');

      await tester.pumpWidget(app('Lora'));
      await tester.pumpAndSettle();
      expect(fieldOf(tester).style.fontFamily, 'Lora');
    });
  });

  group('WInput with a family class', () {
    testWidgets('draws in that family, typed text and placeholder', (
      tester,
    ) async {
      await pump(
        tester,
        const WInput(placeholder: 'Code', className: 'font-[Mono]'),
      );

      expect(fieldOf(tester).style.fontFamily, 'Mono');
      expect(fieldOf(tester).strutStyle.fontFamily, 'Mono');
      expect(paintedStyle(tester, 'Code').fontFamily, 'Mono');
    });

    testWidgets('looks for a missing glyph where a WText does', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'flex flex-col',
          children: [
            WText('12', className: 'font-[Mono]'),
            WInput(value: '34', className: 'font-[Mono]'),
          ],
        ),
      );

      expect(
        fieldOf(tester).style.fontFamilyFallback,
        paintedStyle(tester, '12').fontFamilyFallback,
      );
    });

    testWidgets('keeps a family of the placeholder class', (tester) async {
      await pump(
        tester,
        const WInput(placeholder: 'Code', placeholderClassName: 'font-[Mono]'),
      );

      expect(paintedStyle(tester, 'Code').fontFamily, 'Mono');
      expect(fieldOf(tester).style.fontFamily, 'Inter');
    });
  });

  group('The ambient family reaches', () {
    testWidgets('a WFormInput', (tester) async {
      await pump(tester, WFormInput(label: 'Name', initialValue: 'Ada'));

      expect(fieldOf(tester).style.fontFamily, 'Inter');
      expect(paintedStyle(tester, 'Name').fontFamily, 'Inter');
    });

    testWidgets('the search field of a WSelect, as its options', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Inter'),
          home: WindTheme(
            data: WindThemeData(syncWithSystem: false),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: WSelect<int>(
                  searchable: true,
                  onChange: (_) {},
                  options: const [SelectOption(value: 1, label: 'One')],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(WSelect<int>));
      await tester.pumpAndSettle();

      expect(fieldOf(tester).style.fontFamily, 'Inter');
      expect(paintedStyle(tester, 'One').fontFamily, 'Inter');
    });
  });
}
