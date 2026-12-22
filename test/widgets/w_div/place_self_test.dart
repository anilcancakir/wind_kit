import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _box = ValueKey<String>('box');
const Key _badge = ValueKey<String>('badge');

const Widget _tenByTen = SizedBox(key: _box, width: 10, height: 10);

/// Pins [child] at the screen's top-left inside a [width] x [height] slot, so
/// every offset below is measured from the slot's origin.
Widget _slot(
  Widget child, {
  double width = 300,
  double? height,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Directionality(
        textDirection: textDirection,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, height: height, child: child),
        ),
      ),
    ),
  );
}

/// The same slot, but handing [child] loose constraints up to its size.
Widget _looseSlot(Widget child) {
  return _slot(Align(alignment: Alignment.topLeft, child: child), height: 100);
}

void main() {
  setUp(WindParser.clearCache);

  group('place-items-* on a grid places each item in its cell', () {
    Future<Offset> placeIn(
      WidgetTester tester,
      String grid, {
      int before = 0,
      WindStyle? style,
    }) async {
      await tester.pumpWidget(
        _slot(
          WDiv(
            className: 'w-full h-full $grid',
            style: style,
            children: [
              for (var i = 0; i < before; i++)
                const SizedBox(width: 10, height: 30),
              _tenByTen,
            ],
          ),
          height: 100,
        ),
      );
      return tester.getTopLeft(find.byKey(_box));
    }

    testWidgets('a single child sits in the middle of the box', (tester) async {
      expect(
        await placeIn(tester, 'grid place-items-center'),
        const Offset(145, 45),
      );
    });

    testWidgets('a single child sits at the bottom end', (tester) async {
      expect(
        await placeIn(tester, 'grid place-items-end'),
        const Offset(290, 90),
      );
    });

    testWidgets('an item is centred in its column and row', (tester) async {
      // Two columns of 150 and one row of 30, itself centred in the 100.
      expect(
        await placeIn(tester, 'grid grid-cols-2 place-items-center', before: 1),
        const Offset(220, 45),
      );
    });

    testWidgets('an item sits at the end of its column and row', (
      tester,
    ) async {
      // The row of 30 fills 70 to 100, so an item at its start would be at 70.
      expect(
        await placeIn(tester, 'grid grid-cols-2 place-items-end', before: 1),
        const Offset(290, 90),
      );
    });

    testWidgets('an alignment from style: places by both of its halves', (
      tester,
    ) async {
      expect(
        await placeIn(
          tester,
          'grid grid-cols-2',
          before: 1,
          style: const WindStyle(contentAlignment: Alignment.bottomCenter),
        ),
        const Offset(220, 90),
      );
    });

    for (final box in ['', 'relative']) {
      testWidgets('a short row keeps its columns ($box)', (tester) async {
        // Three columns of 100, the third one empty.
        expect(
          await placeIn(
            tester,
            '$box grid grid-cols-3 place-items-center',
            before: 1,
          ),
          const Offset(145, 45),
        );
      });
    }

    testWidgets('a grid without it keeps its two columns', (tester) async {
      await placeIn(tester, 'grid', before: 1);
      expect(tester.getSize(find.byKey(_box)).width, 150);
    });
  });

  group('self-* in a flex column moves along the horizontal cross axis', () {
    Future<Offset> placeIn(
      WidgetTester tester,
      String column,
      String child,
    ) async {
      await tester.pumpWidget(
        _slot(
          WDiv(
            className: column,
            children: [WDiv(className: child, child: _tenByTen)],
          ),
        ),
      );
      return tester.getTopLeft(find.byKey(_box));
    }

    testWidgets('self-start sits at the start of a stretched column', (
      tester,
    ) async {
      expect(await placeIn(tester, 'flex flex-col', 'self-start'), Offset.zero);
    });

    testWidgets('self-end sits at the end of a stretched column', (
      tester,
    ) async {
      expect(
        await placeIn(tester, 'flex flex-col', 'self-end'),
        const Offset(290, 0),
      );
    });

    testWidgets('self-center sits in the middle', (tester) async {
      expect(
        await placeIn(tester, 'flex flex-col items-start', 'self-center'),
        const Offset(145, 0),
      );
    });

    testWidgets('self-start overrides items-center', (tester) async {
      expect(
        await placeIn(tester, 'flex flex-col items-center', 'self-start'),
        Offset.zero,
      );
    });

    testWidgets('self-auto defers to the parent items-*', (tester) async {
      expect(
        await placeIn(tester, 'flex flex-col items-end', 'self-auto'),
        const Offset(290, 0),
      );
    });

    testWidgets('a later self-auto cancels an earlier self-*', (tester) async {
      expect(
        await placeIn(
          tester,
          'flex flex-col items-end',
          'self-start self-auto',
        ),
        const Offset(290, 0),
      );
    });

    testWidgets('self-stretch fills the column width under items-center', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slot(
          const WDiv(
            className: 'flex flex-col items-center',
            children: [WDiv(key: _box, className: 'self-stretch h-4 bg-white')],
          ),
        ),
      );

      expect(tester.getSize(find.byKey(_box)), const Size(300, 16));
    });

    testWidgets('a decorated self-center box keeps its content width', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slot(
          const WDiv(
            className: 'flex flex-col items-start',
            children: [
              WDiv(className: 'self-center bg-white', child: _tenByTen),
            ],
          ),
        ),
      );

      final Finder decorated = find.byType(DecoratedBox).last;
      expect(tester.getSize(decorated), const Size(10, 10));
      expect(tester.getTopLeft(decorated), const Offset(145, 0));
    });
  });

  group('self-* in a flex row moves along the vertical cross axis', () {
    testWidgets('self-end sits at the bottom of the row', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(
            className: 'flex flex-row',
            children: [WDiv(className: 'self-end', child: _tenByTen)],
          ),
        ),
      );

      expect(tester.getTopLeft(find.byKey(_box)), const Offset(0, 90));
    });

    testWidgets('self-stretch fills the row height', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(
            className: 'flex flex-row',
            children: [WDiv(key: _box, className: 'self-stretch w-4 bg-white')],
          ),
        ),
      );

      expect(tester.getSize(find.byKey(_box)), const Size(16, 100));
    });
  });

  group('a single child outside a flex parent', () {
    Future<Rect> place(
      WidgetTester tester,
      String className, {
      TextDirection textDirection = TextDirection.ltr,
    }) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          textDirection: textDirection,
          WDiv(className: className, child: _tenByTen),
        ),
      );
      return tester.getRect(find.byKey(_box));
    }

    testWidgets('justify-self-start sits at the start, centred vertically', (
      tester,
    ) async {
      expect(
        await place(tester, 'justify-self-start'),
        const Rect.fromLTWH(0, 45, 10, 10),
      );
    });

    testWidgets('justify-self-end sits at the end, centred vertically', (
      tester,
    ) async {
      expect(
        await place(tester, 'justify-self-end'),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
    });

    testWidgets('justify-self-start follows the text direction', (
      tester,
    ) async {
      expect(
        await place(
          tester,
          'justify-self-start',
          textDirection: TextDirection.rtl,
        ),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
    });

    testWidgets('place-self-end sits in the bottom-end corner', (tester) async {
      expect(
        await place(tester, 'place-self-end'),
        const Rect.fromLTWH(290, 90, 10, 10),
      );
    });

    testWidgets('place-self-start sits in the top-start corner', (
      tester,
    ) async {
      expect(
        await place(tester, 'place-self-start'),
        const Rect.fromLTWH(0, 0, 10, 10),
      );
    });

    testWidgets('place-self-center sits in the middle', (tester) async {
      expect(
        await place(tester, 'place-self-center'),
        const Rect.fromLTWH(145, 45, 10, 10),
      );
    });

    testWidgets('self-* and justify-self-* set one axis each', (tester) async {
      expect(
        await place(tester, 'self-center justify-self-end'),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
      WindParser.clearCache();
      expect(
        await place(tester, 'justify-self-start self-end'),
        const Rect.fromLTWH(0, 90, 10, 10),
      );
    });

    testWidgets('a later justify-self-* overrides the place-self-* axis', (
      tester,
    ) async {
      expect(
        await place(tester, 'place-self-end justify-self-start'),
        const Rect.fromLTWH(0, 90, 10, 10),
      );
    });

    testWidgets('place-self-stretch fills a loose slot', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(className: 'place-self-stretch', child: _tenByTen),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(0, 0, 300, 100),
      );
    });

    testWidgets('justify-self-stretch fills the width only', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(className: 'justify-self-stretch', child: _tenByTen),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(0, 45, 300, 10),
      );
    });

    testWidgets('self-stretch with justify-self-end fills the height only', (
      tester,
    ) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(
            className: 'self-stretch justify-self-end',
            child: _tenByTen,
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(290, 0, 10, 100),
      );
    });
  });

  group('place-items-* sets where the content of the box sits', () {
    testWidgets('a relative box centres its in-flow child', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(
            className: 'relative w-40 h-20 place-items-center',
            children: [
              _tenByTen,
              WDiv(
                className: 'absolute top-0 right-0',
                child: SizedBox(key: _badge, width: 4, height: 4),
              ),
            ],
          ),
        ),
      );

      expect(tester.getTopLeft(find.byKey(_box)), const Offset(75, 35));
      // Absolute children still resolve against the whole box.
      expect(tester.getTopLeft(find.byKey(_badge)), const Offset(156, 0));
    });

    testWidgets('a relative box with a single child places it', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(
            className: 'relative w-40 h-20 place-items-end',
            child: _tenByTen,
          ),
        ),
      );

      expect(tester.getTopLeft(find.byKey(_box)), const Offset(150, 70));
    });

    testWidgets('a decorated box centres its child', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          const WDiv(
            className: 'w-40 h-20 bg-white place-items-center',
            child: _tenByTen,
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(75, 35, 10, 10),
      );
    });

    testWidgets('a bare box places its child in the slot', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(className: 'place-items-start', child: _tenByTen),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(0, 0, 10, 10),
      );
    });
  });

  group('an explicit auto resets its axis', () {
    Future<Rect> place(WidgetTester tester, String className) async {
      WindParser.clearCache();
      await tester.pumpWidget(
        _looseSlot(WDiv(className: className, child: _tenByTen)),
      );
      return tester.getRect(find.byKey(_box));
    }

    testWidgets('justify-self-auto after place-self-end', (tester) async {
      expect(
        await place(tester, 'place-self-end justify-self-auto'),
        const Rect.fromLTWH(0, 90, 10, 10),
      );
    });

    testWidgets('justify-self-auto after place-self-stretch', (tester) async {
      expect(
        await place(tester, 'place-self-stretch justify-self-auto'),
        const Rect.fromLTWH(0, 0, 10, 100),
      );
    });

    testWidgets('self-auto after place-self-end', (tester) async {
      expect(
        await place(tester, 'place-self-end self-auto'),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
    });
  });

  group('a relative flex box places its Stack children as a block', () {
    // A relative box draws a `Stack`, not a `Row`, around a single child and
    // around its absolute children, so the flex axis says nothing about them.
    testWidgets('its single child places on both axes', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(
            className: 'relative flex',
            child: WDiv(className: 'justify-self-end', child: _tenByTen),
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
    });

    testWidgets('an absolute child places on both axes', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(
            className: 'relative flex',
            children: [
              WDiv(
                className: 'self-end',
                child: SizedBox(key: _badge, width: 10, height: 10),
              ),
              WDiv(
                className: 'absolute inset-0 justify-self-end',
                child: _tenByTen,
              ),
            ],
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_box)),
        const Rect.fromLTWH(290, 45, 10, 10),
      );
    });
  });

  group('self-* in a right-to-left column', () {
    Future<double> leftOf(WidgetTester tester, String className) async {
      WindParser.clearCache();
      await tester.pumpWidget(
        _slot(
          textDirection: TextDirection.rtl,
          WDiv(
            className: 'flex flex-col items-center',
            children: [WDiv(className: className, child: _tenByTen)],
          ),
        ),
      );
      return tester.getTopLeft(find.byKey(_box)).dx;
    }

    testWidgets('self-start sits at the right edge', (tester) async {
      expect(await leftOf(tester, 'self-start'), 290);
    });

    testWidgets('self-end sits at the left edge', (tester) async {
      expect(await leftOf(tester, 'self-end'), 0);
    });
  });

  group('self-* never moves a child along the main axis', () {
    const Widget a = SizedBox(width: 10, height: 10);
    const Widget c = SizedBox(width: 10, height: 10);

    Future<Rect> placeIn(
      WidgetTester tester,
      String parent,
      String child, {
      List<Widget> before = const [],
      List<Widget> after = const [],
    }) async {
      WindParser.clearCache();
      await tester.pumpWidget(
        _slot(
          height: 100,
          WDiv(
            className: parent,
            children: [
              ...before,
              WDiv(className: child, child: _tenByTen),
              ...after,
            ],
          ),
        ),
      );
      return tester.getRect(find.byKey(_box));
    }

    testWidgets('a justify-between row keeps the main-axis position', (
      tester,
    ) async {
      const String row = 'flex flex-row justify-between';
      expect(
        await placeIn(tester, row, 'self-start', before: [a], after: [c]),
        const Rect.fromLTWH(145, 0, 10, 10),
      );
      expect(
        await placeIn(tester, row, 'self-end', before: [a], after: [c]),
        const Rect.fromLTWH(145, 90, 10, 10),
      );
      expect(
        await placeIn(tester, row, 'self-stretch', before: [a], after: [c]),
        const Rect.fromLTWH(145, 0, 10, 100),
      );
    });

    testWidgets('an overflow-hidden row keeps the main-axis position', (
      tester,
    ) async {
      expect(
        await placeIn(tester, 'flex flex-row overflow-hidden', 'self-end'),
        const Rect.fromLTWH(0, 90, 10, 10),
      );
    });

    testWidgets('a growing child fills its main-axis share', (tester) async {
      expect(
        await placeIn(tester, 'flex flex-row', 'flex-1 self-end'),
        const Rect.fromLTWH(0, 90, 300, 10),
      );
    });

    testWidgets('a wrap run keeps the child in line', (tester) async {
      expect(
        await placeIn(tester, 'wrap', 'self-end', after: [c]),
        const Rect.fromLTWH(0, 0, 10, 10),
      );
    });

    testWidgets('a grid cell keeps its width under self-*', (tester) async {
      // The cell hands its child a tight width, so the box fills the cell
      // with or without a self-* class; only the vertical axis is the
      // child's to place.
      expect(
        await placeIn(tester, 'grid grid-cols-2', 'self-end', after: [c]),
        const Rect.fromLTWH(0, 0, 150, 10),
      );
      expect(
        await placeIn(tester, 'grid grid-cols-2', 'self-start', after: [c]),
        const Rect.fromLTWH(0, 0, 150, 10),
      );
    });

    testWidgets('justify-self-* places horizontally in a grid cell', (
      tester,
    ) async {
      expect(
        await placeIn(
          tester,
          'grid grid-cols-2',
          'justify-self-end',
          after: [c],
        ),
        const Rect.fromLTWH(140, 0, 10, 10),
      );
    });

    testWidgets('justify-self-* leaves a row child to items-*', (tester) async {
      expect(
        await placeIn(tester, 'flex flex-row items-end', 'justify-self-end'),
        const Rect.fromLTWH(0, 90, 10, 10),
      );
    });

    testWidgets('place-self-* takes only its cross component in a column', (
      tester,
    ) async {
      expect(
        await placeIn(tester, 'flex flex-col', 'place-self-end'),
        const Rect.fromLTWH(290, 0, 10, 10),
      );
    });
  });

  group('a self-* child coming and going keeps its siblings', () {
    testWidgets('a focused input keeps its text and its focus', (tester) async {
      final FocusNode node = FocusNode();
      addTearDown(node.dispose);
      Widget form({required bool error}) => _slot(
        WDiv(
          className: 'flex flex-col',
          children: [
            WInput(focusNode: node),
            if (error) const WText('bad', className: 'self-end'),
          ],
        ),
      );
      String typed() => tester
          .widget<EditableText>(find.byType(EditableText))
          .controller
          .text;

      await tester.pumpWidget(form(error: false));
      await tester.enterText(find.byType(EditableText), 'typed');

      for (final bool error in [true, false]) {
        await tester.pumpWidget(form(error: error));
        expect(typed(), 'typed');
        expect(node.hasPrimaryFocus, isTrue);
      }
    });

    for (final String parent in [
      'flex flex-row',
      'wrap',
      'grid grid-cols-2',
      'grid grid-cols-2 items-stretch',
      'relative flex flex-col',
    ]) {
      testWidgets('the children of a "$parent" stay mounted', (tester) async {
        Widget page({required bool placed}) => _slot(
          height: 100,
          WDiv(
            className: parent,
            children: [
              const _StateProbe(),
              if (placed) const WText('bad', className: 'self-end'),
            ],
          ),
        );

        await tester.pumpWidget(page(placed: false));
        final State before = tester.state(find.byType(_StateProbe));

        for (final bool placed in [true, false]) {
          await tester.pumpWidget(page(placed: placed));
          expect(tester.state(find.byType(_StateProbe)), same(before));
        }
      });
    }
  });

  group('self-* on a widget that renders through a WDiv', () {
    /// The x of [_tenByTen] in a row whose free space a both-axes `Align`
    /// would fill and move it along.
    Future<Offset> placeInRow(WidgetTester tester, Widget child) async {
      WindParser.clearCache();
      await tester.pumpWidget(
        _slot(
          height: 100,
          WDiv(
            className: 'flex flex-row justify-between',
            children: [child, const SizedBox(width: 10, height: 10)],
          ),
        ),
      );
      return tester.getTopLeft(find.byKey(_box));
    }

    const WDiv placed = WDiv(className: 'self-end', child: _tenByTen);
    const Offset direct = Offset(0, 90);

    testWidgets('places a direct WDiv on the cross axis only', (tester) async {
      expect(await placeInRow(tester, placed), direct);
    });

    testWidgets('places a WCard as a direct WDiv', (tester) async {
      expect(
        await placeInRow(
          tester,
          const WCard(className: 'self-end', child: _tenByTen),
        ),
        direct,
      );
    });

    testWidgets('places a WDiv inside a WAnchor as a direct one', (
      tester,
    ) async {
      expect(
        await placeInRow(tester, WAnchor(onTap: () {}, child: placed)),
        direct,
      );
      expect(
        await placeInRow(
          tester,
          const WDiv(className: 'self-end hover:bg-white', child: _tenByTen),
        ),
        direct,
      );
    });

    testWidgets('places a WDiv inside an Expanded as a direct one', (
      tester,
    ) async {
      expect((await placeInRow(tester, const Expanded(child: placed))).dy, 90);
      expect(tester.getSize(find.byKey(_box)).width, 290);
    });

    testWidgets('places a WBadge at the main-axis start of its share', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          const WDiv(
            className: 'flex flex-row justify-between',
            children: [
              WBadge('New', className: 'self-end'),
              SizedBox(width: 10, height: 10),
            ],
          ),
        ),
      );

      final Rect label = tester.getRect(find.text('New'));
      expect(label.left, 8);
      expect(label.bottom, greaterThan(90));
    });

    testWidgets('places a WCheckbox on the cross axis only', (tester) async {
      await tester.pumpWidget(
        _slot(
          height: 100,
          WDiv(
            className: 'flex flex-row justify-between',
            children: [
              WCheckbox(value: false, onChanged: (_) {}, className: 'self-end'),
              const SizedBox(width: 10, height: 10),
            ],
          ),
        ),
      );

      final Finder box = find.descendant(
        of: find.byType(WCheckbox),
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getRect(box.first), const Rect.fromLTWH(0, 80, 20, 20));
    });

    testWidgets('places the tabs of a WTabs on the cross axis only', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slot(
          WTabs(
            tabs: const ['A'],
            selectedIndex: 0,
            onChanged: (_) {},
            listClassName: 'flex flex-row justify-between h-20',
            tabClassName: 'self-end',
            panelBuilder: (_) => const SizedBox.shrink(),
          ),
        ),
      );

      expect(tester.getBottomLeft(find.text('A')), const Offset(0, 80));
    });

    testWidgets('leaves a WDiv inside another box to that box', (tester) async {
      Future<Offset> aloneIn(Widget Function(Widget) box) =>
          placeInRow(tester, box(placed));

      // Each box is 40 by 40 at the row's top start; `self-end` outside a
      // flex parent is its bottom-end corner.
      expect(
        await aloneIn((Widget it) => WDiv(className: 'w-10 h-10', child: it)),
        const Offset(30, 30),
      );
      expect(
        await aloneIn(
          (Widget it) =>
              WButton(onTap: () {}, className: 'w-10 h-10', child: it),
        ),
        const Offset(30, 30),
      );
      expect(
        await aloneIn(
          (Widget it) => WAnchor(
            onTap: () {},
            child: SizedBox(width: 40, height: 40, child: it),
          ),
        ),
        const Offset(30, 30),
      );
      // Flutter types an AspectRatio as a proxy box, yet it lays its child
      // out: here as a square of the row's 100.
      expect(
        await aloneIn((Widget it) => AspectRatio(aspectRatio: 1, child: it)),
        const Offset(90, 90),
      );
      // A plain Flutter column has its own axes.
      expect(
        await aloneIn(
          (Widget it) => WAnchor(
            onTap: () {},
            child: SizedBox(width: 40, child: Column(children: [it])),
          ),
        ),
        const Offset(30, 0),
      );
    });
  });

  group('the other widgets that read self-*', () {
    testWidgets('WText self-end sits at the end of a column', (tester) async {
      await tester.pumpWidget(
        _slot(
          const WDiv(
            className: 'flex flex-col',
            children: [WText('Hi', className: 'self-end')],
          ),
        ),
      );

      expect(tester.getTopRight(find.text('Hi')).dx, 300);
    });

    testWidgets('WButton self-start keeps its own width at the start', (
      tester,
    ) async {
      await tester.pumpWidget(
        _slot(
          WDiv(
            className: 'flex flex-col',
            children: [
              WButton(
                onTap: () {},
                className: 'self-start px-2',
                child: _tenByTen,
              ),
            ],
          ),
        ),
      );

      expect(tester.getSize(find.byType(WAnchor)), const Size(26, 10));
      expect(tester.getTopLeft(find.byType(WAnchor)), Offset.zero);
    });

    testWidgets('WButton self-stretch fills the cross axis', (tester) async {
      Widget button() => WButton(
        onTap: () {},
        className: 'self-stretch px-2',
        child: _tenByTen,
      );

      await tester.pumpWidget(
        _slot(
          WDiv(className: 'flex flex-col items-center', children: [button()]),
        ),
      );
      expect(
        tester.getRect(find.byType(WAnchor)),
        const Rect.fromLTWH(0, 0, 300, 10),
      );

      WindParser.clearCache();
      await tester.pumpWidget(
        _slot(
          height: 100,
          WDiv(className: 'flex flex-row', children: [button()]),
        ),
      );
      expect(
        tester.getRect(find.byType(WAnchor)),
        const Rect.fromLTWH(0, 0, 26, 100),
      );
    });

    testWidgets('WButton places itself by an alias that expands to self-*', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: WindTheme(
            data: WindThemeData(aliases: {'btn-trailing': 'self-end px-2'}),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                child: WDiv(
                  className: 'flex flex-col',
                  children: [
                    WButton(
                      onTap: () {},
                      className: 'btn-trailing',
                      child: _tenByTen,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getRect(find.byType(WAnchor)),
        const Rect.fromLTWH(274, 0, 26, 10),
      );
    });

    testWidgets('WButton reads disabled:self-* while disabled', (tester) async {
      await tester.pumpWidget(
        _slot(
          WDiv(
            className: 'flex flex-col',
            children: [
              WButton(
                onTap: () {},
                disabled: true,
                className: 'px-2 disabled:self-end',
                child: _tenByTen,
              ),
            ],
          ),
        ),
      );

      expect(
        tester.getRect(find.byType(WAnchor)),
        const Rect.fromLTWH(274, 0, 26, 10),
      );
    });

    testWidgets('WButton reads loading:self-* while loading', (tester) async {
      await tester.pumpWidget(
        _slot(
          WDiv(
            className: 'flex flex-col',
            children: [
              WButton(
                onTap: () {},
                isLoading: true,
                className: 'px-2 loading:self-end',
                child: _tenByTen,
              ),
            ],
          ),
        ),
      );

      // The spinner replaces the label, so only the placement is pinned:
      // the button hugs the end of the column.
      final Rect anchor = tester.getRect(find.byType(WAnchor));
      expect(anchor.right, 300);
      expect(anchor.left, greaterThan(0));
    });

    testWidgets('WButton justify-self-stretch fills the width', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          WButton(
            onTap: () {},
            className: 'justify-self-stretch px-2',
            child: _tenByTen,
          ),
        ),
      );

      expect(tester.getSize(find.byType(WAnchor)).width, 300);
    });

    testWidgets('WButton place-items-center centres its label', (tester) async {
      await tester.pumpWidget(
        _looseSlot(
          WButton(
            onTap: () {},
            className: 'w-20 h-10 place-items-center',
            child: _tenByTen,
          ),
        ),
      );

      expect(tester.getTopLeft(find.byKey(_box)), const Offset(35, 15));
    });
  });
}

/// A child whose [State] identity shows whether it was remounted.
class _StateProbe extends StatefulWidget {
  const _StateProbe();

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}
