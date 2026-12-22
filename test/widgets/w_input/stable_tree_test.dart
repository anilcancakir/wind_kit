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

  group('WInput focus node swap', () {
    const String ringed = 'p-3 rounded-lg focus:ring-2 focus:ring-blue-500';

    bool ringPaints(WidgetTester tester) =>
        foregroundBoxes(tester)
            .any((box) => (box.decoration as BoxDecoration).border != null);

    testWidgets('a swapped-in node decides whether the ring paints', (
      tester,
    ) async {
      final FocusNode focused = makeNode('focused');
      final FocusNode idle = makeNode('idle');
      Widget field(FocusNode node) =>
          wrapWithTheme(WInput(focusNode: node, className: ringed));

      await tester.pumpWidget(field(focused));
      focused.requestFocus();
      await tester.pump();
      expect(ringPaints(tester), isTrue);

      await tester.pumpWidget(field(idle));
      expect(idle.hasFocus, isFalse);
      expect(ringPaints(tester), isFalse);
    });

    testWidgets('a node that already holds focus paints the ring at once', (
      tester,
    ) async {
      final FocusNode elsewhere = makeNode('elsewhere');
      final FocusNode idle = makeNode('idle');
      // The node keeps its focus as the field takes it over from the Focus.
      Widget page(FocusNode node) => wrapWithTheme(
        Column(
          children: [
            WInput(focusNode: node, className: ringed),
            if (node == idle)
              Focus(focusNode: elsewhere, child: const SizedBox(height: 10)),
          ],
        ),
      );

      await tester.pumpWidget(page(idle));
      elsewhere.requestFocus();
      await tester.pump();
      expect(ringPaints(tester), isFalse);

      await tester.pumpWidget(page(elsewhere));
      expect(elsewhere.hasFocus, isTrue);
      expect(ringPaints(tester), isTrue);
    });
  });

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

    // Each case: the className under test, what it must render as while
    // unfocused (the className without its focus token) and while focused
    // (the focus token applied as a plain class).
    final List<({String full, String rest, String focused, bool inColumn})>
    cases = [
      (
        full: 'p-3 rounded-lg focus:m-2',
        rest: 'p-3 rounded-lg',
        focused: 'p-3 rounded-lg m-2',
        inColumn: false,
      ),
      (
        full: 'p-3 rounded-lg focus:w-64',
        rest: 'p-3 rounded-lg',
        focused: 'p-3 rounded-lg w-64',
        inColumn: false,
      ),
      (
        full: 'p-3 rounded-lg focus:h-20',
        rest: 'p-3 rounded-lg',
        focused: 'p-3 rounded-lg h-20',
        inColumn: false,
      ),
      (
        full: 'p-3 rounded-lg focus:flex-1',
        rest: 'p-3 rounded-lg',
        focused: 'p-3 rounded-lg flex-1',
        inColumn: true,
      ),
      (
        full: 'p-3 rounded-lg focus:flex-auto',
        rest: 'p-3 rounded-lg',
        focused: 'p-3 rounded-lg flex-auto',
        inColumn: true,
      ),
      (
        full: 'p-3 rounded-lg flex-auto focus:flex-1',
        rest: 'p-3 rounded-lg flex-auto',
        focused: 'p-3 rounded-lg flex-1',
        inColumn: true,
      ),
      (
        full: 'p-3 rounded-lg flex-auto focus:flex-none',
        rest: 'p-3 rounded-lg flex-auto',
        focused: 'p-3 rounded-lg flex-none',
        inColumn: true,
      ),
    ];

    const Key siblingKey = ValueKey('flex sibling');

    // The column carries an `Expanded` sibling: how much of the 600px it gets
    // shows the field's flex factor even when the field is loose and sized to
    // its text, so a wrong factor cannot hide behind an unchanged field size.
    Widget host(Widget field, {required bool inColumn}) {
      return wrapWithTheme(
        inColumn
            ? Column(
                children: [
                  const Expanded(child: SizedBox.expand(key: siblingKey)),
                  field,
                ],
              )
            : Align(alignment: Alignment.topLeft, child: field),
      );
    }

    for (final c in cases) {
      testWidgets('${c.full} renders as its states say and keeps the suffix', (
        tester,
      ) async {
        final FocusNode field = makeNode('field');
        final FocusNode suffix = makeNode('suffix');

        Future<(Size, double)> measure(
          String className, {
          bool focus = false,
        }) async {
          final FocusNode node = makeNode('probe');
          // A fresh mount each time, so no state carries over from a probe.
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            host(
              WInput(focusNode: node, className: className),
              inColumn: c.inColumn,
            ),
          );
          if (focus) {
            node.requestFocus();
            await tester.pump();
          }
          return (
            tester.getSize(find.byType(WInput)),
            c.inColumn ? tester.getSize(find.byKey(siblingKey)).height : 0.0,
          );
        }

        final rest = await measure(c.rest);
        final focused = await measure(c.focused);
        expect(focused, isNot(rest), reason: 'the focus token must matter');
        expect(await measure(c.full), rest);
        expect(await measure(c.full, focus: true), focused);

        // The same className with a focusable suffix: never remounted.
        await tester.pumpWidget(
          host(
            input(field: field, suffix: suffix, className: c.full),
            inColumn: c.inColumn,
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

    for (final String className in [
      'p-3 error:ring-2 error:ring-red-500',
      'p-3 error:m-2',
      'p-3 error:w-64',
    ]) {
      testWidgets('$className switching on while typing keeps the suffix', (
        tester,
      ) async {
        final FocusNode field = makeNode('field');
        final FocusNode suffix = makeNode('suffix');
        Widget page(Set<String> states) => wrapWithTheme(
          Align(
            alignment: Alignment.topLeft,
            child: WInput(
              focusNode: field,
              className: className,
              states: states,
              suffix: _FocusableSuffix(focusNode: suffix),
            ),
          ),
        );

        await tester.pumpWidget(page(const {}));
        field.requestFocus();
        await tester.pump();
        final State<_FocusableSuffix> before = tester.state(
          find.byType(_FocusableSuffix),
        );

        await tester.pumpWidget(page(const {'error'}));
        expect(tester.state(find.byType(_FocusableSuffix)), same(before));
        expect(field.hasPrimaryFocus, isTrue);
        expect(
          foregroundBoxes(tester)
              .any((box) => (box.decoration as BoxDecoration).border != null),
          className.contains('ring'),
        );

        await tester.pumpWidget(page(const {}));
        expect(tester.state(find.byType(_FocusableSuffix)), same(before));
      });
    }

    testWidgets('a focus class inside an alias used as alias/N still applies', (
      tester,
    ) async {
      final FocusNode field = makeNode('field');
      final FocusNode suffix = makeNode('suffix');
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(
              aliases: {
                'field': 'p-3 bg-white focus:ring-2 focus:ring-blue-500',
              },
            ),
            child: Scaffold(
              body: input(field: field, suffix: suffix, className: 'field/80'),
            ),
          ),
        ),
      );
      final State<_FocusableSuffix> before = tester.state(
        find.byType(_FocusableSuffix),
      );

      expect(foregroundBoxes(tester), hasLength(1));

      field.requestFocus();
      await tester.pump();

      final Border outline =
          (foregroundBoxes(tester).single.decoration as BoxDecoration).border!
              as Border;
      expect(outline.top.width, 2);

      suffix.requestFocus();
      await tester.pump();

      expect(tester.state(find.byType(_FocusableSuffix)), same(before));
    });
  });
}
