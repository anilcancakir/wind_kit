import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// `WDiv` puts a widget of its own around some children (the column stretch,
/// a row's `Expanded` and `Flexible`, a `basis-*` box, a grid cell, a
/// `Positioned`). Flutter matches siblings by the key of the outermost widget,
/// so without a key on that wrapper a keyed child was matched by position and
/// lost its State when a sibling before it came or went (#421).
void main() {
  setUp(WindParser.clearCache);

  /// A container whose middle child comes and goes above the [last] one.
  Future<void> pumpList(
    WidgetTester tester, {
    required String container,
    required String sibling,
    required bool showMiddle,
    required Widget last,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              child: WDiv(
                className: container,
                children: [
                  WDiv(className: sibling),
                  if (showMiddle) WDiv(className: sibling),
                  last,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  const cases =
      <({String wrapper, String container, String sibling, String child})>[
        (
          wrapper: 'the column stretch',
          container: 'flex flex-col gap-3',
          sibling: 'h-4',
          child: 'flex flex-row',
        ),
        (
          wrapper: 'the Expanded of a w-full row child',
          container: 'flex flex-row',
          sibling: 'w-full h-4',
          child: 'w-full',
        ),
        (
          wrapper: 'the Flexible of a justify-between row',
          container: 'flex flex-row justify-between',
          sibling: 'w-4 h-4',
          child: 'h-4',
        ),
        (
          wrapper: 'the Flexible of an overflow-hidden row',
          container: 'flex flex-row overflow-hidden',
          sibling: 'w-4 h-4',
          child: 'h-4',
        ),
        (
          wrapper: 'a fixed basis box',
          container: 'flex flex-row',
          sibling: 'basis-[40px] h-4',
          child: 'basis-[40px]',
        ),
        (
          wrapper: 'a fractional basis box',
          container: 'flex flex-row',
          sibling: 'basis-1/4 h-4',
          child: 'basis-1/2',
        ),
        (
          wrapper: 'a grid cell',
          container: 'grid grid-cols-2',
          sibling: 'h-4',
          child: 'h-4',
        ),
        (
          wrapper: 'a place-items grid cell',
          container: 'grid grid-cols-2 place-items-center',
          sibling: 'w-4 h-4',
          child: 'w-10',
        ),
        (
          wrapper: 'the Positioned of an absolute child',
          container: 'relative w-40 h-40',
          sibling: 'absolute top-0 w-4 h-4',
          child: 'absolute top-2 left-2',
        ),
        (
          wrapper: 'the Positioned of a percentage offset',
          container: 'relative w-40 h-40',
          sibling: 'absolute top-0 w-4 h-4',
          child: 'absolute left-[10%]',
        ),
      ];

  group('a keyed child keeps its State and focus under', () {
    for (final (:wrapper, :container, :sibling, :child) in cases) {
      testWidgets(wrapper, (tester) async {
        Future<void> pump({required bool showMiddle}) => pumpList(
          tester,
          container: container,
          sibling: sibling,
          showMiddle: showMiddle,
          last: WDiv(
            key: const ValueKey<String>('last'),
            className: child,
            child: const _Field(),
          ),
        );

        await pump(showMiddle: false);
        final _FieldState field = tester.state(find.byType(_Field));
        field.node.requestFocus();
        await tester.pump();
        expect(field.node.hasFocus, isTrue);

        // The sibling comes, then goes.
        for (final bool showMiddle in [true, false]) {
          await pump(showMiddle: showMiddle);

          expect(tester.state(find.byType(_Field)), same(field));
          expect(field.node.hasFocus, isTrue);
        }
      });
    }
  });

  testWidgets('a GlobalKey child keeps its State, also into another WDiv', (
    tester,
  ) async {
    final GlobalKey key = GlobalKey();
    Widget last() =>
        WDiv(key: key, className: 'flex flex-row', child: const _Field());

    await pumpList(
      tester,
      container: 'flex flex-col',
      sibling: 'h-4',
      showMiddle: false,
      last: last(),
    );
    final _FieldState field = tester.state(find.byType(_Field));

    await pumpList(
      tester,
      container: 'flex flex-col',
      sibling: 'h-4',
      showMiddle: true,
      last: last(),
    );
    expect(tester.state(find.byType(_Field)), same(field));

    await pumpList(
      tester,
      container: 'flex flex-col',
      sibling: 'h-4',
      showMiddle: true,
      last: WDiv(className: 'flex flex-col', children: [last()]),
    );
    expect(tester.takeException(), isNull);
    expect(tester.state(find.byType(_Field)), same(field));
  });

  testWidgets('an unkeyed child leaves its wrapper unkeyed', (tester) async {
    await pumpList(
      tester,
      container: 'flex flex-col',
      sibling: 'h-4',
      showMiddle: true,
      last: const WDiv(child: _Field()),
    );

    final Column column = tester.widget(find.byType(Column));
    expect(column.children, hasLength(3));
    expect(
      column.children.map((Widget child) => child.key),
      everyElement(null),
    );
  });

  testWidgets('two siblings with one key are reported, as in a Column', (
    tester,
  ) async {
    const Key key = ValueKey<String>('twice');

    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: const WDiv(
            className: 'flex flex-col',
            children: [
              WDiv(key: key, className: 'h-4'),
              WDiv(key: key, className: 'h-4'),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException().toString(), contains('Duplicate keys found'));
  });

  testWidgets('a wrapper key never equals a key the caller wrote', (
    WidgetTester tester,
  ) async {
    const Key key = ValueKey<String>('a');

    await tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(),
          child: const WDiv(
            className: 'flex flex-col items-stretch',
            children: [
              WDiv(key: key, className: 'h-4'),
              SizedBox(key: ValueKey<Key>(key), height: 4),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}

/// Holds a focus node, so a remount shows both as another State and as lost
/// focus.
class _Field extends StatefulWidget {
  const _Field();

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  final FocusNode node = FocusNode();

  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(focusNode: node, child: const SizedBox(width: 20, height: 10));
  }
}
