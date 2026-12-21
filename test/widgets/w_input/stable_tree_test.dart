import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: child),
    ),
  );
}

FocusNode makeNode(String label) {
  final FocusNode node = FocusNode(debugLabel: label);
  addTearDown(node.dispose);
  return node;
}

/// A focusable adornment that keeps one [State] for as long as it stays
/// mounted, so a remount shows up as a different instance.
class _FocusableSuffix extends StatefulWidget {
  const _FocusableSuffix({required this.focusNode});

  final FocusNode focusNode;

  @override
  State<_FocusableSuffix> createState() => _FocusableSuffixState();
}

class _FocusableSuffixState extends State<_FocusableSuffix> {
  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      child: const SizedBox(width: 24, height: 24),
    );
  }
}

Widget input({
  required FocusNode field,
  required FocusNode suffix,
  required String className,
}) {
  return WInput(
    focusNode: field,
    className: className,
    suffix: _FocusableSuffix(focusNode: suffix),
  );
}

Iterable<DecoratedBox> foregroundBoxes(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(WInput),
          matching: find.byType(DecoratedBox),
        ),
      )
      .where((box) => box.position == DecorationPosition.foreground);
}

void main() {
  setUp(WindParser.clearCache);

  group('WInput stable tree', () {
    const String ringed = 'p-3 rounded-lg focus:ring-2 focus:ring-blue-500';

    testWidgets('focus moving to the suffix keeps the suffix mounted', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(input(field: field, suffix: suffix, className: ringed)),
      );

      field.requestFocus();
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      suffix.requestFocus();
      await tester.pump();

      expect(suffix.hasPrimaryFocus, isTrue);
      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });

    testWidgets('Tab from the field lands on the suffix and stays there', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(input(field: field, suffix: suffix, className: ringed)),
      );

      field.requestFocus();
      await tester.pump();
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(suffix.hasPrimaryFocus, isTrue);
      expect(field.hasFocus, isFalse);
      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });

    testWidgets('the ring paints while focused and not otherwise', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(input(field: field, suffix: suffix, className: ringed)),
      );

      // The wrapper stays mounted while unfocused and paints nothing.
      expect(foregroundBoxes(tester), hasLength(1));
      expect(
        (foregroundBoxes(tester).single.decoration as BoxDecoration).border,
        isNull,
      );

      field.requestFocus();
      await tester.pump();

      expect(foregroundBoxes(tester), hasLength(1));
      final Border outline =
          (foregroundBoxes(tester).single.decoration as BoxDecoration).border!
              as Border;
      expect(outline.top.width, 2);
      expect(outline.top.strokeAlign, BorderSide.strokeAlignOutside);

      suffix.requestFocus();
      await tester.pump();

      expect(foregroundBoxes(tester), hasLength(1));
      expect(
        (foregroundBoxes(tester).single.decoration as BoxDecoration).border,
        isNull,
      );
    });

    testWidgets('a field with no ring class emits no foreground box', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(
          input(field: field, suffix: suffix, className: 'p-3 rounded-lg'),
        ),
      );

      expect(foregroundBoxes(tester), isEmpty);

      field.requestFocus();
      await tester.pump();

      expect(foregroundBoxes(tester), isEmpty);
    });

    testWidgets('the unfocused ring wrapper does not hit the square corners', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              child: input(
                field: field,
                suffix: suffix,
                className: 'p-3 rounded-3xl focus:ring-2 focus:ring-blue-500',
              ),
            ),
          ),
        ),
      );

      // Half a pixel in from the corner lies outside a 24px corner radius.
      final Offset corner =
          tester.getTopLeft(find.byType(WInput)) + const Offset(0.5, 0.5);
      final HitTestResult result = HitTestResult();
      tester.binding.hitTestInView(result, corner, tester.view.viewId);

      expect(
        result.path.any((HitTestEntry entry) {
          final HitTestTarget target = entry.target;
          return target is RenderDecoratedBox &&
              target.position == DecorationPosition.foreground;
        }),
        isFalse,
      );
    });

    for (final String focusLayout in [
      'focus:m-2',
      'focus:w-64',
      'focus:h-20',
    ]) {
      testWidgets('$focusLayout keeps the suffix mounted across focus', (
        tester,
      ) async {
        final FocusNode field = makeNode('field');
        final FocusNode suffix = makeNode('suffix');
        await tester.pumpWidget(
          wrapWithTheme(
            Align(
              alignment: Alignment.topLeft,
              child: input(
                field: field,
                suffix: suffix,
                className: 'p-3 rounded-lg $focusLayout',
              ),
            ),
          ),
        );
        final State<_FocusableSuffix> before = tester.state(
          find.byType(_FocusableSuffix),
        );

        field.requestFocus();
        await tester.pump();
        expect(tester.state(find.byType(_FocusableSuffix)), same(before));

        suffix.requestFocus();
        await tester.pump();

        expect(suffix.hasPrimaryFocus, isTrue);
        expect(tester.state(find.byType(_FocusableSuffix)), same(before));
      });
    }

    testWidgets('focus:flex-1 keeps the suffix mounted across focus', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        wrapWithTheme(
          Row(
            children: [
              input(
                field: field,
                suffix: suffix,
                className: 'p-3 w-64 rounded-lg focus:flex-1',
              ),
            ],
          ),
        ),
      );
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      field.requestFocus();
      await tester.pump();
      suffix.requestFocus();
      await tester.pump();

      expect(suffix.hasPrimaryFocus, isTrue);
      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });
  });
}
