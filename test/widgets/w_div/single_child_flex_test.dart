import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_single_child_row.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _child = ValueKey('child');

Widget _page(Widget child) => MaterialApp(
  home: WindTheme(
    data: WindThemeData(syncWithSystem: false),
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 800, child: child),
      ),
    ),
  ),
);

Widget _box(Widget child) => WDiv(
  className: 'w-full h-30 flex items-center justify-center',
  child: child,
);

void main() {
  setUp(WindParser.clearCache);

  group('w-full on the single child of a flex box', () {
    testWidgets('fills the row as a WImage', (tester) async {
      await tester.pumpWidget(
        _page(
          _box(
            WImage(
              key: _child,
              image: MemoryImage(_pixel),
              className: 'w-full h-full object-cover',
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(_child)).width, 800);
    });

    testWidgets('fills the row as a WDiv', (tester) async {
      await tester.pumpWidget(
        _page(_box(const WDiv(key: _child, className: 'w-full'))),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(_child)).width, 800);
    });
  });

  testWidgets('basis-1/2 on the single child is half of the row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(
        const WDiv(
          className: 'w-full flex',
          child: WDiv(key: _child, className: 'basis-1/2 h-10'),
        ),
      ),
    );

    expect(tester.getSize(find.byKey(_child)), const Size(400, 40));
  });

  testWidgets('a single child without w-full keeps its size and place', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(_box(const SizedBox(key: _child, width: 100, height: 40))),
    );

    expect(
      tester.getRect(find.byKey(_child)),
      const Rect.fromLTWH(350, 40, 100, 40),
    );
  });

  group('a limit on the single child', () {
    testWidgets('cuts w-full and leaves the child centred', (tester) async {
      await tester.pumpWidget(
        _page(
          const WDiv(
            className: 'w-full flex justify-center',
            child: WDiv(key: _child, className: 'w-full max-w-[300px] h-10'),
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_child)),
        const Rect.fromLTWH(250, 0, 300, 40),
      );
    });

    for (final (String kind, WindStyle style) in [
      ('pixels', const WindStyle(constraints: BoxConstraints(maxWidth: 300))),
      ('a share', const WindStyle(maxWidthFraction: 0.375)),
    ]) {
      testWidgets('cuts w-full from its style: in $kind', (tester) async {
        await tester.pumpWidget(
          _page(
            WDiv(
              className: 'w-full flex justify-center',
              child: WDiv(key: _child, className: 'w-full h-10', style: style),
            ),
          ),
        );

        expect(
          tester.getRect(find.byKey(_child)),
          const Rect.fromLTWH(250, 0, 300, 40),
        );
      });
    }

    testWidgets('cuts the w-full of a button too', (tester) async {
      await tester.pumpWidget(
        _page(
          WDiv(
            className: 'w-full flex justify-center',
            child: WButton(
              key: _child,
              className: 'w-full max-w-[300px] h-10',
              onTap: () {},
              child: const Text('Save'),
            ),
          ),
        ),
      );

      final Rect button = tester.getRect(find.byKey(_child));
      expect((button.left, button.width), (250, 300));
    });

    testWidgets('leaves the row as wide as the child', (tester) async {
      await tester.pumpWidget(
        _page(
          const WDiv(
            className: 'flex flex-col items-center',
            children: [
              WDiv(
                className: 'flex',
                child: WDiv(
                  key: _child,
                  className: 'w-full max-w-[120px] h-10',
                ),
              ),
            ],
          ),
        ),
      );

      expect(
        tester.getRect(find.byKey(_child)),
        const Rect.fromLTWH(340, 0, 120, 40),
      );
    });
  });

  for (final String className in ['overflow-hidden', 'justify-between']) {
    testWidgets('$className lets a long Text wrap', (tester) async {
      await tester.pumpWidget(
        _page(
          WDiv(
            className: 'w-full flex $className',
            child: Text('word ' * 30, key: _child),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(_child)).width, lessThanOrEqualTo(800));
    });
  }

  group('where no parent bounds the width', () {
    /// Lays [child] out in a row, which bounds the width of no child.
    Future<void> pumpUnbounded(WidgetTester tester, Widget child) =>
        tester.pumpWidget(
          _page(Row(mainAxisSize: MainAxisSize.min, children: [child])),
        );

    for (final String justify in [
      'justify-between',
      'justify-around',
      'justify-evenly',
    ]) {
      testWidgets('$justify keeps the width of the child', (tester) async {
        await pumpUnbounded(
          tester,
          WDiv(
            className: 'flex items-center $justify',
            child: const WDiv(key: _child, className: 'w-20 h-10'),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byKey(_child)), const Size(80, 40));
      });
    }

    testWidgets('a w-full image keeps its own width', (tester) async {
      await pumpUnbounded(
        tester,
        WDiv(
          className: 'flex',
          child: WImage(
            key: _child,
            image: MemoryImage(_pixel),
            className: 'w-full h-10',
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('a w-full table with a minimum scrolls', (tester) async {
      await tester.pumpWidget(
        _page(
          const UnconstrainedBox(
            child: SizedBox(
              width: 300,
              child: WDiv(
                className: 'overflow-x-auto',
                child: WDiv(
                  className: 'flex',
                  child: WDiv(
                    key: _child,
                    className: 'w-full min-w-[600px] h-10',
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(_child)).width, 600);
    });

    testWidgets('a dry layout gives the size of the real one', (tester) async {
      await pumpUnbounded(
        tester,
        const WDiv(
          className: 'flex justify-between',
          child: WDiv(key: _child, className: 'w-20 h-10'),
        ),
      );
      final RenderBox row = tester.renderObject(
        find.byType(WindSingleChildRow),
      );

      expect(row.getDryLayout(const BoxConstraints()), const Size(80, 40));
    });

    testWidgets('a dry baseline is that of the child', (tester) async {
      await pumpUnbounded(
        tester,
        const WDiv(
          className: 'flex justify-between',
          child: Text('Save', key: _child),
        ),
      );
      double? baselineOf(Finder finder) => tester
          .renderObject<RenderBox>(finder)
          .getDryBaseline(const BoxConstraints(), TextBaseline.alphabetic);

      final double? row = baselineOf(find.byType(WindSingleChildRow));
      expect(row, isNotNull);
      expect(row, baselineOf(find.text('Save')));
    });
  });

  testWidgets('a widget that returns Expanded is left alone', (tester) async {
    await tester.pumpWidget(
      _page(
        WDiv(
          className: 'w-full flex justify-between',
          child: Builder(
            builder: (_) =>
                const Expanded(child: SizedBox(key: _child, height: 10)),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(_child)).width, 800);
  });

  testWidgets('w-full coming and going keeps the single child mounted', (
    tester,
  ) async {
    Widget at(String className) => _page(_box(WDiv(className: className)));
    final Finder child = find.byType(WDiv).last;

    await tester.pumpWidget(at('h-10'));
    final Element mounted = tester.element(child);

    for (final String className in ['h-10 w-full', 'h-10']) {
      await tester.pumpWidget(at(className));
      expect(tester.element(child), same(mounted));
    }
  });

  testWidgets('a clip or a justify coming and going keeps it mounted too', (
    tester,
  ) async {
    Widget at(String className) =>
        _page(WDiv(className: 'flex $className', child: const _Probe()));

    await tester.pumpWidget(at('justify-start'));
    final State<StatefulWidget> mounted = tester.state(find.byType(_Probe));

    for (final String className in ['justify-between', 'justify-start']) {
      await tester.pumpWidget(at(className));
      expect(tester.state(find.byType(_Probe)), same(mounted));
    }
  });

  testWidgets('a share on the single child comes and goes in place', (
    tester,
  ) async {
    Widget at(String share) =>
        _page(_box(WDiv(className: share, child: const _Probe())));

    await tester.pumpWidget(at('flex-1'));
    final State<StatefulWidget> mounted = tester.state(find.byType(_Probe));

    await tester.pumpWidget(at('flex-none'));
    expect(tester.state(find.byType(_Probe)), same(mounted));

    await tester.pumpWidget(at('flex-1'));
    expect(tester.state(find.byType(_Probe)), same(mounted));
  });
}

class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20);
}

final Uint8List _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);
