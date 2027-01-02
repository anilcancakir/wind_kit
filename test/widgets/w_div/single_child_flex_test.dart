import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  testWidgets('w-full coming and going keeps the single child mounted', (
    tester,
  ) async {
    Widget at(String className) =>
        _page(_box(WDiv(key: _child, className: className)));

    await tester.pumpWidget(at('h-10'));
    final Element mounted = tester.element(find.byKey(_child));

    await tester.pumpWidget(at('h-10 w-full'));

    expect(tester.element(find.byKey(_child)), same(mounted));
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
