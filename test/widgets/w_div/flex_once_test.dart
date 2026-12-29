import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// A flex container that is also a flex child takes one flex wrapper, whoever
/// puts it there: the child itself, or the `WDiv` row around it (#486).
const Key childKey = Key('child');

/// The `Expanded` and `Flexible` widgets between the box of [childKey] and the
/// render object of the flex around it, outermost last.
List<Flexible> wrappersOf(WidgetTester tester) {
  final List<Flexible> found = [];
  tester.element(find.byKey(childKey)).visitAncestorElements((Element above) {
    if (above.widget case final Flexible wrapper) found.add(wrapper);

    return above is! RenderObjectElement;
  });
  // The child's own wrapper sits below its element, above its first box.
  void visit(Element element) {
    if (element.widget case final Flexible wrapper) found.add(wrapper);
    if (element is! RenderObjectElement) element.visitChildren(visit);
  }

  tester.element(find.byKey(childKey)).visitChildren(visit);

  return found;
}

/// A flex row of [classes]. Its title takes a share only where the row itself
/// always has a width to share.
WDiv container(String classes, {bool shares = true}) => WDiv(
  key: childKey,
  className: 'flex flex-row items-center gap-3 $classes',
  children: [
    WDiv(className: shares ? 'flex-1' : '', child: const WText('Title')),
  ],
);

Future<void> pumpAt(WidgetTester tester, double width, Widget body) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  return tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(),
        child: Scaffold(body: Center(child: body)),
      ),
    ),
  );
}

/// Each host a flex child is tested in.
final Map<String, Widget Function(Widget)> hosts = {
  'a WDiv row': (Widget child) => WDiv(
    className: 'flex flex-row items-center gap-4 p-4 w-96 h-40',
    children: [child, const WText('Close')],
  ),
  'a WDiv column': (Widget child) => WDiv(
    className: 'flex flex-col gap-4 w-96 h-96',
    children: [child, const WText('Close')],
  ),
  'a native Row': (Widget child) => SizedBox(
    width: 384,
    height: 160,
    child: Row(children: [child, const Text('Close')]),
  ),
};

void main() {
  setUp(WindParser.clearCache);

  for (final MapEntry(key: name, value: host) in hosts.entries) {
    group('a flex container in $name', () {
      for (final String classes in const [
        'flex-1',
        'flex-auto',
        'flex-2',
        'grow',
        'shrink',
        'flex-1 self-start',
        'flex-1 self-center',
        'flex-1 self-end',
        'flex-1 self-stretch',
        'flex-1 w-full',
      ]) {
        testWidgets('takes one wrapper for "$classes"', (tester) async {
          await pumpAt(tester, 900, host(container(classes)));

          expect(tester.takeException(), isNull);
          expect(wrappersOf(tester), hasLength(1));
        });

        testWidgets('takes one wrapper as md: switches "$classes"', (
          tester,
        ) async {
          final String prefixed = classes
              .split(' ')
              .map((String token) => 'md:$token')
              .join(' ');
          for (final double width in const [500.0, 900.0, 500.0]) {
            await pumpAt(
              tester,
              width,
              host(container(prefixed, shares: false)),
            );

            expect(tester.takeException(), isNull);
            expect(wrappersOf(tester).length, width > 768 ? 1 : lessThan(2));
          }
        });
      }

      for (final String classes in const [
        'self-start',
        'self-center',
        'self-end',
        'self-stretch',
      ]) {
        testWidgets('takes no wrapper for "$classes"', (tester) async {
          await pumpAt(tester, 900, host(container(classes, shares: false)));

          expect(tester.takeException(), isNull);
          expect(wrappersOf(tester).where((w) => w.flex > 0), isEmpty);
        });
      }
    });
  }

  testWidgets('a w-full child of a WDiv row is wrapped by the row alone', (
    tester,
  ) async {
    await pumpAt(tester, 900, hosts['a WDiv row']!(container('w-full')));

    expect(tester.takeException(), isNull);
    expect(wrappersOf(tester), hasLength(1));
  });
}
