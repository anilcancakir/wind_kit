import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void main() {
  setUp(WindParser.clearCache);

  /// [child] in a 400 by 300 box, on a page [page] wide.
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double page = 900,
    bool television = false,
  }) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(page, 600);
    addTearDown(tester.view.reset);

    return tester.pumpWidget(
      MaterialApp(
        home: WindTheme(
          data: WindThemeData(syncWithSystem: false, television: television),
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

    testWidgets('and keeps the fill of a row child any state can widen', (
      tester,
    ) async {
      WindThemeData theme() => WindThemeData(
        syncWithSystem: false,
        aliases: const {'wide-on': 'selected:w-full'},
      );

      for (final (String reason, Widget child) in [
        (
          'read-only input',
          const WInput(
            readOnly: true,
            className: 'w-full w-32 readonly:w-full',
          ),
        ),
        (
          'ticked checkbox',
          WCheckbox(
            value: true,
            onChanged: (_) {},
            className: 'w-full w-6 checked:w-full',
          ),
        ),
        (
          'two states',
          const WDiv(
            states: {'hover', 'focus'},
            className: 'w-full w-32 hover:focus:w-full h-4',
          ),
        ),
        (
          'idle, with two states',
          const WDiv(className: 'w-full w-32 hover:focus:w-full h-4'),
        ),
      ]) {
        await pump(
          tester,
          WDiv(className: 'flex flex-row w-full', children: [child]),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(tester.getSize(find.byWidget(child)).width, 400, reason: reason);
      }

      for (final String className in [
        'w-full w-32 selected:w-full h-4',
        'w-full w-32 wide-on h-4',
      ]) {
        await pump(
          tester,
          WindTheme(
            data: theme(),
            child: WAnchor(
              onTap: () {},
              states: const {'selected'},
              child: WDiv(
                className: 'flex flex-row w-full',
                children: [WDiv(key: box, className: className)],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: className);
        expect(sizeOf(tester).width, 400, reason: className);
      }
    });

    for (final (bool television, double width) in [
      (true, 400.0),
      (false, 128.0),
    ]) {
      testWidgets('and reads tv:focus:w-full with television $television', (
        tester,
      ) async {
        final FocusNode focus = FocusNode();
        addTearDown(focus.dispose);
        await pump(
          tester,
          television: television,
          WDiv(
            className: 'flex flex-row w-full',
            children: [
              WButton(
                key: box,
                focusNode: focus,
                onTap: () {},
                className: 'w-full w-32 h-4 tv:focus:w-full',
                child: const SizedBox(),
              ),
            ],
          ),
        );
        focus.requestFocus();
        await tester.pumpAndSettle();

        expect(focus.hasFocus, isTrue);
        expect(tester.takeException(), isNull);
        expect(sizeOf(tester).width, width);
      });
    }

    // The test platform is Android, so `web:` never holds here.
    for (final (String className, String state, double width) in [
      ('w-full w-32 android:picked:w-full', 'picked', 400.0),
      ('w-full w-32 mobile:picked:w-full', 'picked', 400.0),
      ('w-full w-32 web:hover:w-full', 'hover', 128.0),
    ]) {
      testWidgets('and reads $className under an anchor with $state', (
        tester,
      ) async {
        await pump(
          tester,
          WAnchor(
            onTap: () {},
            states: {state},
            child: WDiv(
              className: 'flex flex-row w-full',
              children: [WDiv(key: box, className: '$className h-4')],
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(sizeOf(tester).width, width);
      });
    }

    testWidgets('and takes the fixed width of a row child no state widens', (
      tester,
    ) async {
      for (final (String className, Set<String>? states) in [
        ('w-full w-32', null),
        ('w-full w-32 hover:w-20', null),
        ('w-full w-32 hover:bg-red-500 focus:h-full', null),
        ('w-full hover:w-full w-32', null),
        ('w-full selected:w-32', const {'selected'}),
        ('w-full selected:w-full md:w-32', null),
        // Another device, and a text size this one has not got.
        ('w-full w-32 web:w-full tv:w-full large-text:w-full', null),
        ('w-full w-32 lg:w-full', null),
      ]) {
        await pump(
          tester,
          WDiv(
            className: 'flex flex-row w-full',
            children: [
              WDiv(key: box, states: states, className: '$className h-4'),
            ],
          ),
        );

        expect(tester.takeException(), isNull, reason: className);
        expect(sizeOf(tester).width, 128, reason: className);
      }
    });
  });
}
