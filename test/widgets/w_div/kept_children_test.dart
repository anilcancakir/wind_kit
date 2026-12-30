import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_flex_child.dart';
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

  // A box whose own share comes or goes keeps its content: the flex puts the
  // share on, so nothing appears around it inside the box.
  Future<void> expectKeptAcross(WidgetTester tester, Widget tree) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(tree);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(EditableText), 'ab');
    await tester.pump();
    final EditableTextState field = tester.state(find.byType(EditableText));

    for (final double width in const [900, 390, 900]) {
      tester.view.physicalSize = Size(width, 844);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(EditableText)), same(field));
      expect(field.textEditingValue.text, 'ab');
      expect(field.widget.focusNode.hasFocus, isTrue);
    }
  }

  final Map<String, Widget Function(String classes)> boxes = {
    'box': (String classes) => WDiv(className: classes, child: const WInput()),
    'anchored box': (String classes) => WAnchor(
      child: WDiv(className: classes, child: const WInput()),
    ),
    'box with an anchor of its own': (String classes) =>
        WDiv(className: 'hover:bg-white $classes', child: const WInput()),
    'anchored box with an anchor of its own': (String classes) => WAnchor(
      child: WDiv(className: 'hover:bg-white $classes', child: const WInput()),
    ),
    'card': (String classes) =>
        WCard(className: classes, child: const WInput()),
  };
  for (final MapEntry(key: name, value: box) in boxes.entries) {
    for (final (String parent, String classes) in const [
      ('flex-row', 'flex-1 md:flex-none w-40'),
      ('flex-row', 'w-64 md:flex-1'),
      ('flex-row justify-between', 'flex-1 md:flex-none w-40'),
      ('flex-row overflow-hidden', 'w-64 md:flex-1'),
      ('flex-col', 'flex-1 md:flex-none'),
      ('flex-col', 'w-64 md:flex-1'),
      ('flex-col md:flex-row', 'w-64 md:flex-1'),
      ('flex-col md:flex-row', 'md:flex-1 w-40'),
    ]) {
      testWidgets('a $name keeps its field as "$classes" crosses md in '
          '"$parent"', (tester) async {
        await expectKeptAcross(
          tester,
          wrap(flex(parent, [box(classes), const WText('end')])),
        );
      });
    }

    testWidgets('a $name keeps its field as a state ends its share', (
      tester,
    ) async {
      Widget tree({required bool folded}) => wrap(
        flex('flex-col', [
          WAnchor(
            states: {if (folded) 'folded'},
            child: flex('flex-col h-40', [box('flex-1 folded:flex-none')]),
          ),
        ]),
      );

      await expectKept(tester, tree(folded: false), tree(folded: true));
    });

    testWidgets('a $name keeps its field as a new className takes a share', (
      tester,
    ) async {
      Widget tree(String classes) => wrap(flex('flex-col', [box(classes)]));

      await expectKept(tester, tree('w-64'), tree('w-64 flex-1'));
    });

    testWidgets('a $name takes no share of a flex that scrolls', (
      tester,
    ) async {
      await expectKeptAcross(
        tester,
        wrap(flex('flex-col overflow-y-auto', [box('w-64 md:flex-1')])),
      );
    });
  }

  // What each of these draws is mounted again with the box, so the element
  // of something inside it has to stay.
  final Map<String, (Widget Function(String), Finder Function())> others = {
    'text': (
      (String classes) => WText('t', className: classes),
      () => find.byType(RichText),
    ),
    'badge': (
      (String classes) => WBadge('t', className: classes),
      () => find.byType(RichText),
    ),
    'checkbox': (
      (String classes) =>
          WCheckbox(value: true, onChanged: (_) {}, className: classes),
      () => find.byType(WIcon),
    ),
    'radio': (
      (String classes) => WRadio<int>(
        value: 1,
        groupValue: 1,
        onChanged: (_) {},
        className: classes,
      ),
      () => find.byType(MouseRegion),
    ),
    'switch': (
      (String classes) =>
          WSwitch(value: true, onChanged: (_) {}, className: classes),
      () => find.byType(MouseRegion),
    ),
    'wheel picker': (
      (String classes) => WWheelPicker<int>(
        items: const [1, 2],
        value: 1,
        onChanged: (_) {},
        labelBuilder: (int item) => '$item',
        className: classes,
      ),
      () => find.byType(Scrollable),
    ),
  };
  for (final MapEntry(key: name, value: other) in others.entries) {
    testWidgets('a $name keeps its content as its share comes and goes', (
      tester,
    ) async {
      final (Widget Function(String) build, Finder Function() inside) = other;
      Widget tree(String classes) =>
          wrap(flex('flex-col', [build('w-40 $classes')]));
      await tester.pumpWidget(tree(''));
      final List<Element> before = inside().evaluate().toList();

      for (final String classes in const ['flex-1', '', 'flex-1']) {
        await tester.pumpWidget(tree(classes));

        expect(tester.takeException(), isNull);
        expect(inside().evaluate().toList(), orderedEquals(before));
      }
    });
  }

  // One widget around a child that names a flex class, on or off, and none
  // around any other. The wrappers of the flex and the share are the ones a
  // box puts on itself otherwise.
  for (final String direction in const ['flex-row', 'flex-col']) {
    testWidgets('a mixed $direction adds one widget per flex class', (
      tester,
    ) async {
      const Widget plain = WDiv(className: 'w-4 h-4');
      const Widget text = WText('t');
      const Widget button = WButton(className: 'flex-1', child: WText('b'));
      const Widget grows = WDiv(className: 'flex-1');
      // The test window is 800 wide, below `xl`.
      const Widget waits = WDiv(className: 'w-4 xl:flex-1');
      const Widget label = WText('g', className: 'flex-1');
      const Widget anchored = WAnchor(child: WDiv(className: 'flex-1'));
      await tester.pumpWidget(
        wrap(
          flex('$direction h-96', const [
            plain,
            text,
            button,
            grows,
            waits,
            label,
            anchored,
          ]),
        ),
      );
      expect(tester.takeException(), isNull);

      /// The widgets between the flex and [child], from the child out.
      List<Type> around(Widget child) {
        final List<Type> types = [];
        tester.element(find.byWidget(child)).visitAncestorElements((
          Element element,
        ) {
          if (element.widget is Flex) return false;
          types.add(element.widget.runtimeType);

          return true;
        });

        return types;
      }

      /// How many elements of [type] stand at or under [child].
      int under(Widget child, Type type) => find
          .descendant(
            of: find.byWidget(child),
            matching: find.byType(type),
            matchRoot: true,
          )
          .evaluate()
          .length;

      for (final Widget child in const [plain, text]) {
        expect(around(child), [KeyedSubtree]);
        expect(under(child, WindFlexTakenScope), 0);
      }
      // A button wraps nothing of its own.
      expect(around(button), [KeyedSubtree]);
      expect(under(button, WindFlexTakenScope), 0);
      for (final Widget child in const [grows, label, anchored]) {
        expect(around(child), [KeyedSubtree, WindFlexTakenScope, Expanded]);
        expect(under(child, Expanded), 0);
      }
      expect(around(waits), [KeyedSubtree, WindFlexTakenScope]);
      expect(under(waits, Expanded), 0);
      // The anchor has had a scope of its own since before.
      expect(under(anchored, WindFlexTakenScope), 1);
      expect(under(grows, WindFlexTakenScope), 0);
      expect(under(label, WindFlexTakenScope), 0);
    });
  }

  // A `GlobalKey` is there to move a box, into a flex and out of it, so such a
  // box keeps its own wrapper and takes it along.
  for (final (String name, Widget Function(Key key) pane) in [
    (
      'box',
      (Key key) => WDiv(key: key, className: 'flex-1', child: const WInput()),
    ),
    (
      'anchored box',
      (Key key) => WAnchor(
        child: WDiv(key: key, className: 'flex-1', child: const WInput()),
      ),
    ),
    (
      'card',
      (Key key) => WCard(key: key, className: 'flex-1', child: const WInput()),
    ),
  ]) {
    testWidgets('a $name with a GlobalKey moves into a flex and back', (
      tester,
    ) async {
      final Widget moved = pane(GlobalKey());

      await expectKept(
        tester,
        wrap(Column(children: [moved])),
        wrap(flex('flex-col', [moved])),
      );
    });
  }

  // A `basis-*` box sizes the child, so no share goes on inside it.
  for (final String parent in const ['flex-row', 'flex-col h-80']) {
    testWidgets('a box keeps its field as a basis takes over, in "$parent"', (
      tester,
    ) async {
      await expectKeptAcross(
        tester,
        wrap(
          flex(parent, const [
            WDiv(className: 'flex-1 md:basis-1/2', child: WInput()),
          ]),
        ),
      );
    });
  }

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
    // Reported, and drawn as before: each of the two has a place of its own.
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsOneWidget);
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

  for (final String direction in const ['flex-row', 'flex-col']) {
    testWidgets('a $direction keeps each text as every className shifts', (
      tester,
    ) async {
      Widget tree(List<String> sizes) => wrap(
        flex(direction, [
          for (final String size in sizes)
            WDiv(className: 'w-24 $size', child: const WInput()),
        ]),
      );
      List<String> texts() => [
        for (final EditableText field in tester.widgetList<EditableText>(
          find.byType(EditableText),
        ))
          field.controller.text,
      ];
      const List<String> small = ['text-sm', 'text-base', 'text-lg'];
      const List<String> large = ['text-base', 'text-lg', 'text-xl'];

      for (final (List<String> from, List<String> to) in [
        (small, large),
        (large, small),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(tree(from));
        for (int i = 0; i < from.length; i++) {
          await tester.enterText(find.byType(EditableText).at(i), 'f$i');
        }
        await tester.pumpWidget(tree(to));

        expect(texts(), ['f0', 'f1', 'f2']);
      }
    });
  }

  // Where no wrapper changes, a text stays where Flutter alone would leave it.
  WDiv input(String classes) =>
      WDiv(className: 'w-24 $classes', child: const WInput());
  const Widget gone = SizedBox.shrink();
  WDiv box(String classes, {Key? key}) =>
      WDiv(key: key, className: classes, child: const WInput());
  const Widget logo = WDiv(className: 'w-10 h-10 bg-blue-500');
  WDiv banner(String classes) =>
      WDiv(className: classes, child: const WText('error'));
  final Widget first = box('p-2', key: const ValueKey('first'));
  final Map<String, (List<Widget>, List<Widget>, List<String>)> moves = {
    'a row is appended before the marked last one': (
      [input('bg-white'), input('bg-black')],
      [input('bg-white'), input('bg-white'), input('bg-black')],
      ['f0', 'f1', ''],
    ),
    'the marked last row is removed': (
      [input('bg-white'), input('bg-white'), input('bg-black')],
      [input('bg-white'), input('bg-black')],
      ['f0', 'f1'],
    ),
    'a placeholder turns into a box before two fields': (
      [gone, input('p-1'), input('p-1')],
      [input('p-1'), input('p-1'), input('p-1')],
      ['', 'f0', 'f1'],
    ),
    'a field and a placeholder trade places': (
      [input('p-1'), gone],
      [gone, input('p-1')],
      [''],
    ),
    'a text turns into a field as classNames shift': (
      [const WText('a'), input('bg-red-500'), input('bg-black')],
      [input('bg-white'), input('bg-white'), input('bg-red-500')],
      ['', 'f0', 'f1'],
    ),
    'a box of a fixed width leaves from above a field': (
      [logo, box('p-2')],
      [box('p-2')],
      ['f0'],
    ),
    'a box of a fixed width comes above a field': (
      [box('p-2')],
      [logo, box('p-2')],
      ['f0'],
    ),
    'a box of a fixed width comes above two fields': (
      [box('p-2'), box('p-2')],
      [logo, box('p-2'), box('p-2')],
      ['f0', 'f1'],
    ),
    'a field of a fixed width leaves from above two': (
      [box('w-24 p-2'), box('p-2'), box('p-2')],
      [box('p-2'), box('p-2')],
      ['f1', 'f2'],
    ),
    'an absolute box leaves from above a field': (
      [const WDiv(className: 'absolute top-0 w-4 h-4'), box('p-2')],
      [box('p-2')],
      ['f0'],
    ),
    // The two that stood in the middle are new, as they are in any flex.
    'a keyed field moves past two others': (
      [first, box('p-2'), box('p-2')],
      [box('p-2'), box('p-2'), first],
      ['', '', 'f0'],
    ),
    'the last row and the banner above it go at once': (
      [banner('p-2'), box('p-2'), box('p-2')],
      [banner('hidden'), box('p-2')],
      ['f0'],
    ),
    'a row and the banner above it come at once': (
      [banner('hidden'), box('p-2')],
      [banner('p-2'), box('p-2'), box('p-2')],
      ['f0', ''],
    ),
    'a plain row gains a field as an earlier one stops growing': (
      [box('flex-1'), box('w-24')],
      [box('w-24'), box('w-24'), box('w-24')],
      ['', 'f1', ''],
    ),
    'a plain row loses a field as an earlier one starts to grow': (
      [box('w-24'), box('w-24'), box('w-24')],
      [box('flex-1'), box('w-24')],
      ['', 'f1'],
    ),
    'a start-aligned column loses a row as its banner gets a width': (
      [banner('p-2'), box('w-24 p-2'), box('w-24 p-2')],
      [banner('w-24 p-2'), box('w-24 p-2')],
      ['f0'],
    ),
  };
  const Map<String, String> parents = {
    'a plain row gains a field as an earlier one stops growing': 'flex-row',
    'a plain row loses a field as an earlier one starts to grow': 'flex-row',
    'a start-aligned column loses a row as its banner gets a width':
        'flex-col items-start',
  };
  for (final MapEntry(key: name, value: move) in moves.entries) {
    testWidgets('keeps each text in place when $name', (tester) async {
      final (List<Widget> from, List<Widget> to, List<String> expected) = move;
      final String parent = parents[name] ?? 'flex-col';
      await tester.pumpWidget(wrap(flex(parent, from)));
      final int fields = find.byType(EditableText).evaluate().length;
      for (int i = 0; i < fields; i++) {
        await tester.enterText(find.byType(EditableText).at(i), 'f$i');
      }
      await tester.pumpWidget(wrap(flex(parent, to)));

      expect([
        for (final EditableText field in tester.widgetList<EditableText>(
          find.byType(EditableText),
        ))
          field.controller.text,
      ], expected);
    });
  }

  // A step of a form swapped for another: the children in the middle are new,
  // so what was typed, a password among it, stays with none of them.
  const Widget go = WButton(child: WText('go'));
  const Widget title = WText('step');
  const Widget icon = WIcon(Icons.lock);
  // With a width, so that a row can lay a field out.
  const Widget code = WInput(className: 'w-20');
  const Widget password = WInput(type: InputType.password, className: 'w-20');
  final Map<String, (List<Widget>, List<Widget>)> swaps = {
    'a password moves into the place of a code': (
      const [title, code, password, go],
      const [icon, title, code, title],
    ),
    'a password takes the place of an email': (
      const [title, code, go],
      const [icon, password, title],
    ),
    'a shorter step keeps a native field in the middle': (
      const [title, TextField(), TextField(obscureText: true), go],
      const [icon, TextField(), title],
    ),
  };
  for (final String parent in const [
    'flex-col',
    'flex-col gap-4',
    'flex-col items-center',
    'flex-row',
    'flex-row gap-4',
  ]) {
    for (final MapEntry(key: name, value: swap) in swaps.entries) {
      // A native field takes no unbounded width, which a row would give it.
      if (name.contains('native') && parent.startsWith('flex-row')) continue;

      testWidgets('$name and shows nothing typed, in $parent', (tester) async {
        final (List<Widget> from, List<Widget> to) = swap;
        await tester.pumpWidget(wrap(flex(parent, from)));
        final int fields = find.byType(EditableText).evaluate().length;
        for (int i = 0; i < fields; i++) {
          await tester.enterText(find.byType(EditableText).at(i), 'secret$i');
        }
        await tester.pumpWidget(wrap(flex(parent, to)));

        expect(tester.takeException(), isNull);
        expect(
          tester
              .widgetList<EditableText>(find.byType(EditableText))
              .map((EditableText field) => field.controller.text),
          everyElement(isEmpty),
        );
      });
    }
  }

  // In a row that pairs its middle, a child is paired with the one at its own
  // place only, so a box that holds a password is not found further along.
  for (final String row in const [
    'justify-between',
    'overflow-hidden',
    'md:justify-between',
  ]) {
    testWidgets('a boxed password is not found further along, in "$row"', (
      tester,
    ) async {
      WDiv box(Widget child) => WDiv(className: 'w-24', child: child);
      const Widget title = WText('step');
      const Widget go = WButton(child: WText('go'));
      await tester.pumpWidget(
        wrap(
          flex('flex-row $row', [
            title,
            box(const WInput(type: InputType.password)),
            go,
          ]),
        ),
      );
      await tester.enterText(find.byType(EditableText), 'secret');
      await tester.pumpWidget(
        wrap(flex('flex-row $row', [go, title, box(const WInput()), title])),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        isEmpty,
      );
    });
  }

  testWidgets('two siblings with one key keep their own State on a rebuild', (
    tester,
  ) async {
    const Key key = ValueKey('same');
    Widget form() => wrap(
      flex('flex-col', const [
        WDiv(key: key, className: 'w-24', child: WInput()),
        WDiv(key: key, className: 'p-2', child: WInput()),
      ]),
    );

    await tester.pumpWidget(form());
    tester.takeException();
    await tester.enterText(find.byType(EditableText).first, 'f0');
    await tester.enterText(find.byType(EditableText).last, 'f1');
    await tester.pumpWidget(form());
    tester.takeException();

    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((EditableText field) => field.controller.text),
      ['f0', 'f1'],
    );
  });

  // Every child of these rows sits in a wrapper, or in a slot of its own, so
  // the flex finds the field behind a sibling of another type.
  for (final String row in const ['overflow-hidden gap-2', 'justify-between']) {
    for (final (String name, Widget field) in const [
      ('an input', WInput()),
      ('a boxed native field', SizedBox(width: 160, child: TextField())),
    ]) {
      testWidgets('$name keeps its text when a search row opens, in "$row"', (
        tester,
      ) async {
        const Widget icon = WIcon(Icons.search);
        await expectKept(
          tester,
          wrap(flex('flex-row $row', [field, icon])),
          wrap(
            flex('flex-row $row', [
              icon,
              field,
              const WButton(child: WText('Cancel')),
            ]),
          ),
        );
      });
    }
  }

  // The children around a password changed with it: what was typed into it
  // shows in no field of the step that follows.
  const Widget secret = WInput(type: InputType.password);
  const Widget next = WButton(child: WText('go'));
  final Map<String, (String, List<Widget>, List<Widget>)> steps = {
    'a column whose text and button take classes': (
      'flex-col',
      const [WText('step'), secret, next],
      const [
        WText('step', className: 'text-center'),
        WInput(),
        WButton(className: 'w-20', child: WText('go')),
      ],
    ),
    // The step centres one of two texts that carry a class already.
    'a column that centres one of its sized texts': (
      'flex-col',
      const [WText('step', className: 'text-sm'), secret, next],
      const [
        WText('step', className: 'text-sm text-center'),
        WInput(),
        WButton(className: 'w-20', child: WText('go')),
      ],
    ),
    'a row beside a child that grows': (
      'flex-row justify-between',
      const [WText('step', className: 'flex-1'), secret, next],
      const [WIcon(Icons.lock), WInput(), WText('step')],
    ),
  };
  for (final double width in const [390, 900]) {
    for (final MapEntry(key: name, value: step) in steps.entries) {
      testWidgets('a typed password shows in no field of $name, at $width', (
        tester,
      ) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        final (String parent, List<Widget> from, List<Widget> to) = step;
        await tester.pumpWidget(wrap(flex(parent, from)));
        tester.takeException();
        await tester.enterText(find.byType(EditableText), 'secret');
        await tester.pumpWidget(wrap(flex(parent, to)));
        tester.takeException();

        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          isEmpty,
        );
      });
    }
  }

  // Two fields that trade places differ in more than their wrapper classes, so
  // neither takes what was typed into the other.
  testWidgets('a field that moved is not taken for a rewrapped one', (
    tester,
  ) async {
    const Widget narrow = WInput(className: 'w-12');
    const Widget based = WInput(className: 'w-full bg-white');
    await tester.pumpWidget(
      wrap(flex('flex-row justify-between', const [narrow, based])),
    );
    await tester.enterText(find.byType(EditableText).first, 'f0');
    await tester.enterText(find.byType(EditableText).last, 'f1');
    await tester.pumpWidget(
      wrap(flex('flex-row justify-between', const [based, narrow])),
    );

    expect(tester.takeException(), isNull);
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((EditableText field) => field.controller.text),
      everyElement(isEmpty),
    );
  });

  // The box is a `Row` under `flex` and its child alone without it, so the
  // display has to stay the same for the content to stay mounted.
  for (final (String open, String closed) in const [
    ('flex-1', 'hidden md:block flex-1'),
    ('flex flex-1', 'hidden md:flex flex-1'),
    ('flex flex-col flex-1', 'hidden md:flex flex-col flex-1'),
  ]) {
    testWidgets('a pane keeps its field from "$open" to "$closed"', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Widget tree(String classes) => wrap(
        flex('', [
          const WText('list'),
          WDiv(className: classes, child: boxedField),
        ]),
      );

      await expectKept(tester, tree(open), tree(closed));
    });
  }

  testWidgets('a widget of the app that flexes itself can start to shrink', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    final Widget tree = wrap(
      flex('flex-row md:justify-between', const [OwnFlex(), WText('end')]),
    );

    for (final double window in const [390, 900, 390, 900]) {
      tester.view.physicalSize = Size(window, 844);
      await tester.pumpWidget(tree);

      expect(tester.takeException(), isNull);
    }
  });
}

/// A widget of the app, which no flex can ask about the classes it draws.
class OwnFlex extends StatelessWidget {
  const OwnFlex({super.key});

  @override
  Widget build(BuildContext context) =>
      const WDiv(className: 'flex-1 md:flex-none md:w-40 h-4');
}
