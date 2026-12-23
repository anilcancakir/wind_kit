import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  setUp(WindParser.clearCache);

  /// [child] in a 400 by 300 box, on a page [page] wide.
  Future<void> pump(WidgetTester tester, Widget child, {double page = 900}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(page, 600);
    addTearDown(tester.view.reset);

    return tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(syncWithSystem: false),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 400,
                  maxHeight: 300,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  const Key box = Key('box');

  Size sizeOf(WidgetTester tester) => tester.getSize(find.byKey(box));

  group('The last size class wins between a fixed size and a fraction', () {
    testWidgets('on a WDiv', (tester) async {
      for (final (String className, Size size) in [
        ('w-full md:w-32 h-4', const Size(128, 16)),
        ('w-1/2 md:w-20 h-4', const Size(80, 16)),
        ('w-32 md:w-full h-4', const Size(400, 16)),
        ('w-4 h-full md:h-10', const Size(16, 40)),
        ('w-4 h-10 md:h-full', const Size(16, 300)),
        ('size-full md:size-8', const Size(32, 32)),
        ('w-full h-4 max-w-20 md:w-32', const Size(80, 16)),
      ]) {
        await pump(tester, WDiv(key: box, className: className));

        expect(sizeOf(tester), size, reason: className);
      }
    });

    testWidgets('only from the breakpoint that sets it', (tester) async {
      const Widget child = WDiv(key: box, className: 'w-full md:w-32 h-4');

      await pump(tester, child, page: 600);
      expect(sizeOf(tester).width, 400);

      await pump(tester, child);
      expect(sizeOf(tester).width, 128);
    });

    testWidgets('on a WButton', (tester) async {
      await pump(
        tester,
        WButton(
          key: box,
          onTap: () {},
          className: 'w-full md:w-32',
          child: const Text('Go'),
        ),
      );

      expect(sizeOf(tester).width, 128);
    });

    testWidgets('on a WInput', (tester) async {
      Future<double> width(String className) async {
        await pump(tester, WInput(key: box, className: className));

        return sizeOf(tester).width;
      }

      expect(await width('w-full md:w-32'), 128);
      expect(await width('w-32 md:w-full'), 400);
      expect(await width('w-32 w-1/2'), await width('w-1/2'));
    });

    testWidgets('and keeps the child when a state changes the kind', (
      tester,
    ) async {
      for (final (String className, double off, double on) in [
        ('w-full selected:w-32', 400.0, 128.0),
        ('w-32 selected:w-full', 128.0, 400.0),
        ('w-full max-w-60 selected:w-32', 240.0, 128.0),
      ]) {
        Widget card(Set<String> states) => WDiv(
          key: box,
          className: 'p-2 $className',
          states: states,
          child: const WInput(),
        );

        await pump(tester, card(const {}));
        final State before = tester.state(find.byType(WInput));
        expect(sizeOf(tester).width, off, reason: className);

        await pump(tester, card(const {'selected'}));
        expect(sizeOf(tester).width, on, reason: className);
        expect(tester.state(find.byType(WInput)), same(before));
      }
    });

    testWidgets('on the child of a row that would fill it', (tester) async {
      Widget row(String className, [String shared = '']) => WDiv(
        className: 'flex flex-row w-full $shared',
        children: [
          WDiv(key: box, className: '$className h-4'),
          const WText('Beside it'),
        ],
      );

      for (final String shared in ['', 'justify-between', 'overflow-hidden']) {
        await pump(tester, row('w-full md:w-32', shared));
        expect(tester.takeException(), isNull);
        expect(sizeOf(tester).width, 128, reason: shared);
      }

      await pump(tester, row('w-full md:w-32'), page: 600);
      expect(
        sizeOf(tester).width,
        400 - tester.getSize(find.byType(WText)).width,
      );

      // A row cannot see that a button is disabled, so a state that would fill
      // keeps the fill, instead of an infinite width in the row.
      for (final String className in [
        'w-full w-32 disabled:w-full',
        'w-full w-32 disabled:w-full focus:w-32',
      ]) {
        await pump(
          tester,
          WDiv(
            className: 'flex flex-row w-full',
            children: [
              WButton(
                key: box,
                disabled: true,
                className: className,
                child: const Text('Go'),
              ),
            ],
          ),
        );
        expect(tester.takeException(), isNull, reason: className);
        expect(sizeOf(tester).width, 400, reason: className);
      }

      await pump(tester, row('w-32 w-full'));
      expect(
        sizeOf(tester).width,
        400 - tester.getSize(find.byType(WText)).width,
      );
    });
  });
}
