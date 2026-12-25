import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _boundary = Key('boundary');

/// A 1 x 1 opaque red PNG.
final Uint8List _redPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLv'
  'AAAAAElFTkSuQmCC',
);

/// A child that keeps State, so a remount shows as a new instance.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 40, height: 40);
}

/// The RGB at each of [points] in the 80 pixel wide [_boundary].
Future<List<List<int>>> _pixels(
  WidgetTester tester,
  List<(int, int)> points,
) async {
  final RenderRepaintBoundary boundary = tester.renderObject(
    find.byKey(_boundary),
  );
  final ByteData data = (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();

    return (await image.toByteData())!;
  }))!;

  return [
    for (final (int x, int y) in points)
      [for (int i = 0; i < 3; i++) data.getUint8((y * 80 + x) * 4 + i)],
  ];
}

/// The CSS `saturate()` matrix for [amount].
List<double> _saturate(double amount) => <double>[
  ...[0.213 + 0.787 * amount, 0.715 - 0.715 * amount],
  ...[0.072 - 0.072 * amount, 0, 0],
  ...[0.213 - 0.213 * amount, 0.715 + 0.285 * amount],
  ...[0.072 - 0.072 * amount, 0, 0],
  ...[0.213 - 0.213 * amount, 0.715 - 0.715 * amount],
  ...[0.072 + 0.928 * amount, 0, 0],
  ...[0, 0, 0, 1, 0],
];

ui.ImageFilter _blur(double sigma) => ui.ImageFilter.blur(
  sigmaX: sigma,
  sigmaY: sigma,
  tileMode: TileMode.mirror,
);

void main() {
  setUp(() {
    WindParser.clearCache();
    TestWidgetsFlutterBinding.ensureInitialized()
            .platformDispatcher
            .views
            .first
            .devicePixelRatio =
        1;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    WindThemeData? theme,
    bool highContrast = false,
  }) => tester.pumpWidget(
    MaterialApp(
      builder: (context, navigator) => MediaQuery(
        data: MediaQuery.of(context).copyWith(highContrast: highContrast),
        child: navigator!,
      ),
      home: WindTheme(
        data: theme ?? WindThemeData(syncWithSystem: false),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );

  Finder backdrop() => find.byType(BackdropFilter);

  ui.ImageFilter filterOf(WidgetTester tester) =>
      tester.widget<BackdropFilter>(backdrop()).filter!;

  BorderRadiusGeometry clipRadiusOf(WidgetTester tester) => tester
      .widget<ClipRRect>(
        find.ancestor(of: backdrop(), matching: find.byType(ClipRRect)).first,
      )
      .borderRadius;

  group('the composed filter', () {
    testWidgets('blurs first, then saturates', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'w-20 h-20 backdrop-blur-md backdrop-saturate-150',
        ),
      );

      expect(
        filterOf(tester),
        ui.ImageFilter.compose(
          outer: ColorFilter.matrix(_saturate(1.5)),
          inner: _blur(12),
        ),
      );
    });

    testWidgets('is the blur alone without a saturation', (tester) async {
      await pump(tester, const WDiv(className: 'w-20 h-20 backdrop-blur-lg'));

      expect(filterOf(tester), _blur(16));
    });

    testWidgets('is the matrix alone without a blur', (tester) async {
      await pump(
        tester,
        const WDiv(className: 'w-20 h-20 backdrop-saturate-[1.9]'),
      );

      expect(filterOf(tester), ColorFilter.matrix(_saturate(1.9)));
    });

    testWidgets('is not built by classes that change nothing', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'w-20 h-20 backdrop-blur-none backdrop-saturate-100',
        ),
      );

      expect(backdrop(), findsNothing);
    });

    testWidgets('is not built without a class', (tester) async {
      await pump(
        tester,
        const WDiv(className: 'w-20 h-20 bg-white rounded-lg', child: _Probe()),
      );

      expect(backdrop(), findsNothing);
      expect(
        find.ancestor(of: find.byType(_Probe), matching: find.byType(Stack)),
        findsNothing,
      );
    });
  });

  group('the clip', () {
    testWidgets('follows rounded-*', (tester) async {
      await pump(
        tester,
        const WDiv(className: 'w-20 h-20 rounded-lg backdrop-blur-md'),
      );

      expect(clipRadiusOf(tester), BorderRadius.circular(8));
    });

    testWidgets('follows a directional radius', (tester) async {
      await pump(
        tester,
        const WDiv(className: 'w-20 h-20 rounded-t-2xl backdrop-blur-md'),
      );

      expect(
        clipRadiusOf(tester),
        const BorderRadius.vertical(top: Radius.circular(16)),
      );
    });

    testWidgets('is square without a radius', (tester) async {
      await pump(tester, const WDiv(className: 'w-20 h-20 backdrop-blur-md'));

      expect(clipRadiusOf(tester), BorderRadius.zero);
    });

    testWidgets('leaves the box, its shadow and its ring outside it', (
      tester,
    ) async {
      await pump(
        tester,
        const WDiv(
          className:
              'w-20 h-20 rounded-lg bg-white/60 shadow-lg ring-2 '
              'backdrop-blur-md',
          child: _Probe(),
        ),
      );

      final Finder clip = find.ancestor(
        of: backdrop(),
        matching: find.byType(ClipRRect),
      );
      expect(
        find.descendant(of: clip, matching: find.byType(DecoratedBox)),
        findsNothing,
      );
      expect(
        find.descendant(of: clip, matching: find.byType(_Probe)),
        findsNothing,
      );
    });

    testWidgets('keeps the box size with or without the filter', (
      tester,
    ) async {
      await pump(
        tester,
        const WDiv(className: 'p-4 bg-white rounded-lg', child: _Probe()),
      );
      final Size plain = tester.getSize(find.byType(WDiv));

      await pump(
        tester,
        const WDiv(
          className: 'p-4 bg-white rounded-lg backdrop-blur-md',
          child: _Probe(),
        ),
      );

      expect(tester.getSize(find.byType(WDiv)), plain);
      expect(tester.getSize(backdrop()), plain);
    });

    testWidgets('covers the padding of a box without decoration', (
      tester,
    ) async {
      await pump(
        tester,
        const WDiv(className: 'p-4 backdrop-blur-md', child: _Probe()),
      );

      expect(tester.getSize(backdrop()), const Size(72, 72));
    });

    testWidgets('keeps the margin out', (tester) async {
      await pump(
        tester,
        const WDiv(className: 'm-4 w-10 h-10 backdrop-blur-md'),
      );

      expect(tester.getSize(backdrop()), const Size(40, 40));
    });
  });

  group('a fraction of a tight parent', () {
    const Map<String, Size> boxes = {
      'w-1/2 h-10': Size(32, 64),
      'h-1/2': Size(64, 32),
      'w-1/2 h-1/2': Size(32, 32),
      'w-1/2 h-full': Size(32, 64),
    };

    for (final MapEntry(key: size, value: box) in boxes.entries) {
      testWidgets('is filtered behind the box alone ($size)', (tester) async {
        await pump(
          tester,
          WDiv(
            className: 'w-16 h-16',
            child: WDiv(
              className: '$size bg-white/60 backdrop-blur-md',
              child: const _Probe(),
            ),
          ),
        );

        expect(tester.getSize(backdrop()), box);
        expect(
          tester.getRect(backdrop()),
          tester.getRect(
            find
                .ancestor(
                  of: find.byType(_Probe),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          ),
        );
      });
    }

    testWidgets('keeps the child when a prefix changes the fraction', (
      tester,
    ) async {
      for (final String width in ['w-full', '']) {
        Widget box(Set<String> states) => WDiv(
          className: 'w-16 h-16',
          child: WDiv(
            className: '$width h-full p-2 selected:w-1/2 backdrop-blur-md',
            states: states,
            child: const _Probe(),
          ),
        );

        await pump(tester, box(const {}));
        final State before = tester.state(find.byType(_Probe));
        expect(tester.getSize(backdrop()), const Size(64, 64));

        await pump(tester, box(const {'selected'}));
        expect(tester.state(find.byType(_Probe)), same(before));
        expect(tester.getSize(backdrop()), const Size(32, 64));
      }
    });

    testWidgets('takes the padding inside, with a background or without', (
      tester,
    ) async {
      for (final String fill in ['', 'bg-white/60 ']) {
        await pump(
          tester,
          WDiv(
            className: 'w-16 h-16',
            child: WDiv(
              className: 'w-1/2 p-2 ${fill}backdrop-blur-md',
              child: const _Probe(),
            ),
          ),
        );

        expect(tester.getSize(backdrop()), const Size(32, 64));
        expect(tester.getSize(find.byType(_Probe)), const Size(16, 48));
      }
    });
  });

  group('taps', () {
    testWidgets('pass through a box whose background is off', (tester) async {
      int taps = 0;
      Widget overlay(Set<String> states) => Stack(
        children: [
          Positioned.fill(child: GestureDetector(onTap: () => taps++)),
          Positioned.fill(
            child: WDiv(
              className: 'open:bg-black/30 open:backdrop-blur-md',
              states: states,
            ),
          ),
        ],
      );

      await pump(tester, overlay(const {}));
      await tester.tapAt(const Offset(200, 200));
      expect(taps, 1);

      await pump(tester, overlay(const {'open'}));
      await tester.tapAt(const Offset(200, 200));
      expect(taps, 1);
    });
  });

  group('prefixes', () {
    testWidgets('dark: switches it on without remounting the child', (
      tester,
    ) async {
      const Widget box = WDiv(
        className: 'w-20 h-20 dark:backdrop-blur-md',
        child: _Probe(),
      );

      await pump(tester, box);
      final State before = tester.state(find.byType(_Probe));
      expect(backdrop(), findsNothing);

      await pump(
        tester,
        box,
        theme: WindThemeData(
          brightness: Brightness.dark,
          syncWithSystem: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(filterOf(tester), _blur(12));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('a breakpoint switches it on', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      const Widget box = WDiv(
        className: 'w-20 h-20 lg:backdrop-blur-md',
        child: _Probe(),
      );

      await pump(tester, box);
      final State before = tester.state(find.byType(_Probe));
      expect(backdrop(), findsNothing);

      tester.view.physicalSize = const Size(1200, 800);
      await tester.pumpAndSettle();

      expect(filterOf(tester), _blur(12));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('hover: switches it on without remounting the child', (
      tester,
    ) async {
      await pump(
        tester,
        const WDiv(
          className: 'w-20 h-20 hover:backdrop-blur-md',
          child: _Probe(),
        ),
      );
      final State before = tester.state(find.byType(_Probe));
      expect(backdrop(), findsNothing);

      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(_Probe)));
      await tester.pump();

      expect(filterOf(tester), _blur(12));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('a custom state switches it on', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'w-20 h-20 open:backdrop-saturate-200',
          states: {'open'},
        ),
      );

      expect(filterOf(tester), ColorFilter.matrix(_saturate(2)));
    });
  });

  group('high contrast', () {
    testWidgets('drops the filter and keeps the child', (tester) async {
      const Widget box = WDiv(
        className: 'w-20 h-20 bg-white/60 backdrop-blur-md',
        child: _Probe(),
      );

      await pump(tester, box);
      final State before = tester.state(find.byType(_Probe));
      expect(backdrop(), findsOneWidget);

      await pump(tester, box, highContrast: true);

      expect(backdrop(), findsNothing);
      expect(tester.state(find.byType(_Probe)), same(before));
    });
  });

  group('widgets with a box of their own', () {
    const String glass = 'rounded-lg bg-white/60 backdrop-blur-md';

    Future<void> expectGlass(WidgetTester tester, Widget widget) async {
      await pump(tester, SizedBox(width: 200, child: widget));

      expect(filterOf(tester), _blur(12));
      expect(clipRadiusOf(tester), BorderRadius.circular(8));
    }

    testWidgets('WButton', (tester) async {
      await expectGlass(
        tester,
        WButton(onTap: () {}, className: glass, child: const Text('Go')),
      );
    });

    testWidgets('WInput', (tester) async {
      await expectGlass(tester, const WInput(className: glass));
    });

    testWidgets('WText', (tester) async {
      await expectGlass(tester, const WText('Hi', className: glass));
    });

    testWidgets('WImage', (tester) async {
      await expectGlass(
        tester,
        WImage(image: MemoryImage(_redPng), className: 'w-10 h-10 $glass'),
      );
    });

    testWidgets('the WSelect menu', (tester) async {
      await pump(
        tester,
        SizedBox(
          width: 200,
          child: WSelect<String>(
            options: const [SelectOption(value: 'a', label: 'Alpha')],
            onChange: (_) {},
            menuClassName: glass,
          ),
        ),
      );
      expect(backdrop(), findsNothing);

      await tester.tap(find.byType(WSelect<String>));
      await tester.pumpAndSettle();

      expect(filterOf(tester), _blur(12));
      expect(clipRadiusOf(tester), BorderRadius.circular(8));
    });
  });

  group('the shadow', () {
    const String glass = 'w-10 h-10 rounded-lg bg-white/56 backdrop-blur-md';

    // Of a 40 x 40 box in the middle of an 80 x 80 white ground: its centre,
    // just inside its top and bottom edges, the ring on three sides, and the
    // ground just below the ring.
    const List<(int, int)> inside = [(40, 40), (40, 21), (40, 58)];
    const List<(int, int)> ring = [(19, 40), (40, 19), (40, 60)];
    const (int, int) below = (40, 63);

    Widget onWhite(Widget box) => RepaintBoundary(
      key: _boundary,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SizedBox(width: 80, height: 80, child: Center(child: box)),
      ),
    );

    /// A shadow changes the ground [below] the box and none of [unchanged].
    Future<void> expectCutOut(
      WidgetTester tester, {
      required Widget Function(String className) box,
      required String className,
      required List<(int, int)> unchanged,
    }) async {
      await pump(tester, onWhite(box(className)));
      final List<List<int>> flat = await _pixels(tester, [...unchanged, below]);
      await pump(tester, onWhite(box('$className shadow-2xl')));
      await tester.pumpAndSettle();
      final List<List<int>> raised = await _pixels(tester, [
        ...unchanged,
        below,
      ]);

      expect(raised.take(unchanged.length), flat.take(unchanged.length));
      expect(raised.last.first, lessThan(flat.last.first));
    }

    final Map<String, Widget Function(String className)> ringed = {
      'WDiv': (className) => WDiv(className: className),
      'WButton': (className) => WButton(
        onTap: () {},
        className: className,
        child: const SizedBox.shrink(),
      ),
    };

    for (final MapEntry(key: name, value: box) in ringed.entries) {
      testWidgets('is cut out of a $name, its ring left whole', (tester) async {
        await expectCutOut(
          tester,
          box: box,
          className: '$glass ring-2 ring-red-500',
          unchanged: [...inside, ...ring],
        );
      });
    }

    testWidgets('is cut out of a WInput', (tester) async {
      await expectCutOut(
        tester,
        box: (className) => WInput(className: className),
        className: glass,
        unchanged: inside,
      );
    });

    testWidgets('stays cut out while duration-* tweens it', (tester) async {
      await pump(
        tester,
        onWhite(
          const WDiv(
            className: '$glass duration-300 hover:shadow-2xl',
            child: _Probe(),
          ),
        ),
      );
      final State before = tester.state(find.byType(_Probe));
      final List<List<int>> flat = await _pixels(tester, inside);

      Future<void> expectCutOut() async {
        final List<List<int>> now = await _pixels(tester, [...inside, below]);

        expect(now.take(3), flat);
        expect(now.last.first, lessThan(255));
      }

      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(_Probe)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await expectCutOut();
      await tester.pumpAndSettle();
      await expectCutOut();

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      await expectCutOut();
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('is painted as before without a backdrop class', (
      tester,
    ) async {
      await pump(
        tester,
        onWhite(const WDiv(className: 'w-10 h-10 bg-white/56 shadow-2xl')),
      );

      final List<List<int>> pixels = await _pixels(tester, [(40, 58)]);

      expect(pixels.single.first, lessThan(255));
    });
  });

  group('painting', () {
    testWidgets('filters what is behind, inside the rounded box only', (
      tester,
    ) async {
      await pump(
        tester,
        const RepaintBoundary(
          key: _boundary,
          child: ColoredBox(
            color: Color(0xFFFF0000),
            child: SizedBox(
              width: 80,
              height: 80,
              child: Center(
                child: WDiv(
                  className: 'w-10 h-10 rounded-2xl backdrop-saturate-0',
                ),
              ),
            ),
          ),
        ),
      );

      // The centre is the grey of pure red, the corner of the box and what is
      // around it stay red.
      expect(await _pixels(tester, [(40, 40), (21, 21), (5, 5)]), [
        [54, 54, 54],
        [255, 0, 0],
        [255, 0, 0],
      ]);
    });
  });
}
