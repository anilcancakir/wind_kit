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

void main() {
  setUp(WindParser.clearCache);

  group('WInput stable tree', () {
    late FocusNode fieldNode;
    late FocusNode suffixNode;

    setUp(() {
      fieldNode = FocusNode(debugLabel: 'field');
      suffixNode = FocusNode(debugLabel: 'suffix');
    });

    tearDown(() {
      fieldNode.dispose();
      suffixNode.dispose();
    });

    Widget ringedInput() {
      return wrapWithTheme(
        WInput(
          focusNode: fieldNode,
          className: 'p-3 rounded-lg focus:ring-2 focus:ring-blue-500',
          suffix: _FocusableSuffix(focusNode: suffixNode),
        ),
      );
    }

    testWidgets('focus moving to the suffix keeps the suffix mounted', (
      tester,
    ) async {
      await tester.pumpWidget(ringedInput());

      fieldNode.requestFocus();
      await tester.pump();
      expect(fieldNode.hasPrimaryFocus, isTrue);
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      suffixNode.requestFocus();
      await tester.pump();

      expect(suffixNode.hasPrimaryFocus, isTrue);
      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });

    testWidgets('Tab from the field lands on the suffix and stays there', (
      tester,
    ) async {
      await tester.pumpWidget(ringedInput());

      fieldNode.requestFocus();
      await tester.pump();
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(suffixNode.hasPrimaryFocus, isTrue);
      expect(fieldNode.hasFocus, isFalse);
      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });

    testWidgets('the ring paints while focused and not otherwise', (
      tester,
    ) async {
      await tester.pumpWidget(ringedInput());

      BoxDecoration? ring() {
        final Iterable<DecoratedBox> foreground = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byType(WInput),
                matching: find.byType(DecoratedBox),
              ),
            )
            .where((box) => box.position == DecorationPosition.foreground);
        return foreground.isEmpty
            ? null
            : foreground.first.decoration as BoxDecoration;
      }

      expect(ring()?.border, isNull);

      fieldNode.requestFocus();
      await tester.pump();

      final Border outline = ring()!.border! as Border;
      expect(outline.top.width, 2);
      expect(outline.top.strokeAlign, BorderSide.strokeAlignOutside);

      suffixNode.requestFocus();
      await tester.pump();

      expect(ring()?.border, isNull);
    });
  });
}
