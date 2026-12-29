import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// A child a flex has drawn is not mounted again when its siblings, its
/// classes or the wrapper around it change (#470). One test per shape of the
/// issue, at a narrow and a wide window.
Widget wrap(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(),
        child: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 360, height: 600, child: child),
            ),
          ),
        ),
      ),
    );

WDiv flex(String classes, List<Widget> children) =>
    WDiv(className: 'flex $classes', children: children);

const WDiv boxedField = WDiv(className: 'w-24', child: WInput());

/// Types into the first field, goes to [after] and back, and finds the same
/// State, text and focus every time.
Future<void> expectKept(
  WidgetTester tester,
  Widget before,
  Widget after,
) async {
  await tester.pumpWidget(before);
  expect(tester.takeException(), isNull);
  await tester.enterText(find.byType(EditableText).first, 'ab');
  await tester.pump();
  final EditableTextState field = tester.state(find.byType(EditableText).first);

  for (final Widget tree in [after, before, after]) {
    await tester.pumpWidget(tree);
    await tester.pump();

    expect(tester.takeException(), isNull);
    final EditableTextState now = tester.state(find.byType(EditableText).first);
    expect(now, same(field));
    expect(now.textEditingValue.text, 'ab');
    expect(now.widget.focusNode.hasFocus, isTrue);
  }
}

void main() {
  setUp(WindParser.clearCache);

  for (final double window in const [390, 900]) {
    group('at $window', () {
      void useWindow(WidgetTester tester) {
        tester.view.physicalSize = Size(window, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
      }

      testWidgets(
        'shape 1: the last child of a nested rtl row goes and comes',
        (tester) async {
          useWindow(tester);
          Widget tree({required bool full}) => wrap(
            flex('justify-between', [
              flex('justify-between', [
                const WCard(className: 'flex-1', child: boxedField),
                const WDiv(
                  className: 'flex flex-col md:flex-1 w-20',
                  child: WInput(),
                ),
                const Padding(padding: EdgeInsets.zero, child: boxedField),
                if (full)
                  const WBadge(
                    'b',
                    className: 'flex-1 md:absolute order-first',
                  ),
              ]),
            ]),
            direction: TextDirection.rtl,
          );

          await expectKept(tester, tree(full: true), tree(full: false));
        },
      );

      testWidgets('shape 2: a boxed field before a card that may leave', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool full}) => wrap(
          flex('justify-around', [
            const WSpacer(className: 'w-full h-2'),
            const WDiv(
              className: 'max-w-xs',
              child: WInput(className: 'w-20'),
            ),
            if (full)
              const WCard(
                className: 'flex-1 md:absolute',
                child: WText('card'),
              ),
          ]),
          direction: TextDirection.rtl,
        );

        await expectKept(tester, tree(full: true), tree(full: false));
      });

      testWidgets('shape 3: a text with a width of its own goes and comes', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool full}) => wrap(
          flex('items-center justify-between gap-2', [
            const WAnchor(
              child: WDiv(className: 'md:hidden truncate', child: boxedField),
            ),
            const WButton(className: 'px-2 shrink-0', child: boxedField),
            const WSpacer(className: 'w-full h-2'),
            if (full) const WText('t', className: 'w-full md:w-32'),
          ]),
        );

        await expectKept(tester, tree(full: true), tree(full: false));
      });

      testWidgets('shape 4: a text arrives before a boxed field', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool hasText}) => wrap(
          flex('items-center justify-between', [
            if (hasText) const WText('t'),
            boxedField,
            const WDiv(className: 'flex-1 md:hidden'),
          ]),
        );

        await expectKept(tester, tree(hasText: false), tree(hasText: true));
      });

      for (final String row in const ['justify-between', 'overflow-hidden']) {
        testWidgets('shape 5: a pane turns responsive beside a field, "$row"', (
          tester,
        ) async {
          useWindow(tester);
          Widget tree({required bool open}) => wrap(
            flex(row, [
              boxedField,
              WDiv(className: open ? 'flex-1' : 'hidden md:flex flex-1'),
            ]),
          );

          await expectKept(tester, tree(open: true), tree(open: false));
        });
      }

      for (final String row in const ['justify-between', 'overflow-hidden']) {
        testWidgets('shape 5: the field inside the pane stays, "$row"', (
          tester,
        ) async {
          // Below md the closed pane is hidden, and draws no field.
          if (window < 768) return;
          useWindow(tester);
          Widget tree({required bool open}) => wrap(
            flex(row, [
              const WDiv(className: 'w-4'),
              WDiv(
                className: open
                    ? 'flex flex-col flex-1'
                    : 'hidden md:flex flex-col flex-1',
                child: const WInput(),
              ),
            ]),
          );

          await expectKept(tester, tree(open: true), tree(open: false));
        });
      }

      testWidgets('shape 6: a box of a column gains a prefixed flex-none', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool open}) => wrap(
          flex('flex-col', [
            WDiv(
              className: open ? 'flex-1' : 'flex-1 md:flex-none',
              child: const WInput(),
            ),
          ]),
        );

        // From md on the box loses its share itself, which mounts its content.
        if (window >= 768) return;
        await expectKept(tester, tree(open: true), tree(open: false));
      });

      testWidgets('shape 7: an input gains a prefixed flex class', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool grows}) => wrap(
          flex('overflow-hidden', [
            WInput(className: grows ? 'w-24 md:flex-1' : 'w-24'),
          ]),
        );

        await expectKept(tester, tree(grows: false), tree(grows: true));
      });

      testWidgets('shape 7: an input gets its first className', (tester) async {
        useWindow(tester);
        Widget tree({required bool classed}) => wrap(
          flex('overflow-hidden', [
            WInput(className: classed ? 'w-24 md:flex-1' : null),
          ]),
        );

        await expectKept(tester, tree(classed: false), tree(classed: true));
      });

      testWidgets('shape 7: a button gains a prefixed flex class', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool grows}) => wrap(
          flex('overflow-hidden', [
            WButton(
              className: grows ? 'w-24 md:flex-1' : 'w-24',
              child: const WInput(),
            ),
          ]),
        );

        await expectKept(tester, tree(grows: false), tree(grows: true));
      });

      testWidgets('shape 7: an anchored box of a column gains one', (
        tester,
      ) async {
        useWindow(tester);
        Widget tree({required bool grows}) => wrap(
          flex('flex-col', [
            WAnchor(
              child: WDiv(
                className: grows ? 'w-64 md:flex-1' : 'w-64',
                child: const WInput(),
              ),
            ),
          ]),
        );

        // From md on the anchor takes a share, which mounts its content.
        if (window >= 768) return;
        await expectKept(tester, tree(grows: false), tree(grows: true));
      });
    });
  }

  testWidgets('shape 8: a field stays at md between two hiding boxes', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final Widget tree = wrap(
      flex('flex-col', const [
        WDiv(className: 'flex-1 grow-0 md:hidden'),
        WInput(),
        WDiv(className: 'flex-1 grow-0 md:hidden'),
      ]),
    );
    await tester.pumpWidget(tree);
    await tester.enterText(find.byType(EditableText), 'ab');
    await tester.pump();
    final EditableTextState field = tester.state(find.byType(EditableText));

    for (final double width in const [900, 390]) {
      tester.view.physicalSize = Size(width, 844);
      await tester.pumpWidget(tree);

      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(EditableText)), same(field));
      expect(field.textEditingValue.text, 'ab');
      expect(field.widget.focusNode.hasFocus, isTrue);
    }
  });

  testWidgets('two siblings with one key are still reported', (tester) async {
    await tester.pumpWidget(
      wrap(
        flex('flex-col', const [
          WText('a', key: ValueKey('same')),
          WText('b', key: ValueKey('same')),
        ]),
      ),
    );

    expect(tester.takeException().toString(), contains('Duplicate keys'));
  });

  testWidgets('one widget instance can stand twice in a flex', (tester) async {
    const Widget twice = WDiv(className: 'h-4 w-4');
    await tester.pumpWidget(wrap(flex('flex-col', const [twice, twice])));

    expect(tester.takeException(), isNull);
    expect(find.byType(WDiv), findsNWidgets(3));
  });

  testWidgets('a child keeps its State as it moves between two others', (
    tester,
  ) async {
    Widget tree(List<Widget> children) => wrap(flex('flex-col', children));
    const Widget keyed = WDiv(
      key: ValueKey('field'),
      className: 'w-24',
      child: WInput(),
    );

    await expectKept(
      tester,
      tree(const [keyed, WText('a'), WText('b')]),
      tree(const [WText('a'), keyed, WText('b')]),
    );
  });
}
