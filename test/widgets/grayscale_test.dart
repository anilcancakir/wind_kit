import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/widgets/wind_grayscale.dart';
import 'package:wind_kit/wind_kit.dart';

const Key _boundary = Key('boundary');

/// A 1 x 1 opaque red PNG.
final Uint8List _redPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLv'
  'AAAAAElFTkSuQmCC',
);

const String _blackSvg =
    '<svg viewBox="0 0 10 10"><rect width="10" height="10" fill="#000"/></svg>';

/// A focusable child that keeps State, so a remount shows as a new instance.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => const SizedBox(width: 40, height: 40);
}

class _CountingPainter extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paints++;
    canvas.drawRect(Offset.zero & size, Paint()..color = _red);
  }

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

const Color _red = Color(0xFFFF0000);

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
  }) => tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: theme ?? WindThemeData(syncWithSystem: false),
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Center(
            child: RepaintBoundary(key: _boundary, child: child),
          ),
        ),
      ),
    ),
  );

  int filters(WidgetTester tester) =>
      tester.layers.whereType<WindGrayscaleLayer>().length;

  /// The colour ([x], [y]) logical pixels from the top left of the content.
  Future<Color> pixel(WidgetTester tester, {int x = 20, int y = 20}) async {
    final RenderRepaintBoundary boundary = tester.renderObject(
      find.byKey(_boundary),
    );
    final ui.Image image = (await tester.runAsync(boundary.toImage))!;
    final ByteData bytes = (await tester.runAsync<ByteData?>(
      () => image.toByteData(format: ui.ImageByteFormat.rawStraightRgba),
    ))!;
    final int offset = (y * image.width + x) * 4;

    return Color.fromARGB(
      bytes.getUint8(offset + 3),
      bytes.getUint8(offset),
      bytes.getUint8(offset + 1),
      bytes.getUint8(offset + 2),
    );
  }

  Matcher near(int r, int g, int b, {int a = 255}) => predicate<Color>((color) {
    bool close(double channel, int expected) =>
        ((channel * 255).round() - expected).abs() <= 1;

    return close(color.r, r) &&
        close(color.g, g) &&
        close(color.b, b) &&
        close(color.a, a);
  }, 'is near ($r, $g, $b, $a)');

  WDiv box(String className, {Set<String>? states, Widget? child}) => WDiv(
    className: 'w-10 h-10 $className',
    states: states,
    child: child ?? const _Probe(),
  );

  group('grayscale paints', () {
    for (final (String hex, int grey) in [
      ('ff0000', 54),
      ('00ff00', 182),
      ('0000ff', 18),
    ]) {
      testWidgets('#$hex as its Rec. 709 luminance', (tester) async {
        await pump(tester, box('bg-[#$hex] grayscale'));

        expect(filters(tester), 1);
        expect(await pixel(tester), near(grey, grey, grey));
      });
    }

    testWidgets('halfway for grayscale-[0.5]', (tester) async {
      await pump(tester, box('bg-[#ff0000] grayscale-[0.5]'));

      expect(await pixel(tester), near(155, 27, 27));
    });

    testWidgets('no filter without an amount', (tester) async {
      for (final String className in [
        'bg-[#ff0000]',
        'bg-[#ff0000] grayscale-0',
        'bg-[#ff0000] grayscale grayscale-0',
        'bg-[#ff0000] grayscale-[2]',
        'bg-[#ff0000] hover:grayscale',
        'bg-[#ff0000] dark:grayscale',
      ]) {
        await pump(tester, box(className));

        expect(filters(tester), 0, reason: className);
        expect(await pixel(tester), near(255, 0, 0), reason: className);
      }
    });

    testWidgets('border, ring, shadow and children in one filter', (
      tester,
    ) async {
      await pump(
        tester,
        Padding(
          padding: const EdgeInsets.all(40),
          child: WDiv(
            className:
                'w-20 h-20 border-8 border-[#ff0000] ring-4 ring-[#00ff00] '
                'shadow-2xl shadow-[#ff0000ff] grayscale',
            child: const ColoredBox(color: Color(0xFF0000FF)),
          ),
        ),
      );

      expect(filters(tester), 1);
      // In the border, the ring, the child and the shadow below the box.
      for (final (int x, int y) in [(44, 80), (38, 80), (80, 80), (80, 128)]) {
        final Color color = await pixel(tester, x: x, y: y);
        expect(color.a, greaterThan(0), reason: '($x, $y) is painted');
        expect(color.r, closeTo(color.g, 0.02), reason: '($x, $y)');
        expect(color.g, closeTo(color.b, 0.02), reason: '($x, $y)');
      }
    });

    testWidgets('the same under opacity and scale', (tester) async {
      await pump(tester, box('bg-[#ff0000] grayscale opacity-60 scale-50'));

      expect(filters(tester), 1);
      expect(await pixel(tester), near(54, 54, 54, a: 153));
      expect(
        find.ancestor(
          of: find.byType(DecoratedBox),
          matching: find.byType(Opacity),
        ),
        findsOneWidget,
      );
      expect((await pixel(tester, x: 2, y: 2)).a, 0);
    });

    testWidgets('inside a flex item', (tester) async {
      await pump(
        tester,
        const WDiv(
          className: 'flex flex-row w-40 h-10',
          children: [
            WDiv(className: 'flex-1 h-10 bg-[#ff0000] grayscale'),
            WDiv(className: 'flex-1 h-10 bg-[#ff0000]'),
          ],
        ),
      );

      expect(tester.takeException(), isNull);
      expect(await pixel(tester), near(54, 54, 54));
      expect(await pixel(tester, x: 120), near(255, 0, 0));
    });

    testWidgets('from an alias, a recipe and the style argument', (
      tester,
    ) async {
      const WindRecipe recipe = WindRecipe(
        base: 'w-10 h-10 bg-[#ff0000]',
        variants: {
          'when': {'past': 'grayscale', 'now': ''},
        },
      );
      for (final Widget child in [
        box('bg-[#ff0000] past'),
        WDiv(className: recipe(variants: {'when': 'past'})),
        const WDiv(
          className: 'w-10 h-10 bg-[#ff0000]',
          style: WindStyle(grayscale: 1),
        ),
      ]) {
        await pump(
          tester,
          child,
          theme: WindThemeData(aliases: {'past': 'grayscale'}),
        );

        expect(filters(tester), 1);
        expect(await pixel(tester), near(54, 54, 54));
      }
    });
  });

  group('grayscale switches', () {
    testWidgets('on a real hover, keeping the child State', (tester) async {
      await pump(tester, box('bg-[#ff0000] hover:grayscale'));
      final State before = tester.state(find.byType(_Probe));
      final TestGesture mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byType(WDiv)));
      await tester.pumpAndSettle();

      expect(filters(tester), 1);
      expect(tester.state(find.byType(_Probe)), same(before));

      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();

      expect(filters(tester), 0);
      expect(await pixel(tester), near(255, 0, 0));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('on dark:, keeping the child State', (tester) async {
      for (final String className in ['dark:grayscale', 'past']) {
        // Unmounted first: a mounted WindTheme keeps its own brightness.
        await tester.pumpWidget(const SizedBox());
        final Map<String, String> aliases = {'past': 'dark:grayscale'};
        await pump(
          tester,
          box(className),
          theme: WindThemeData(syncWithSystem: false, aliases: aliases),
        );
        expect(filters(tester), 0);
        final State before = tester.state(find.byType(_Probe));

        tester
            .element(find.byType(_Probe))
            .windTheme
            .setTheme(
              WindThemeData(
                brightness: Brightness.dark,
                syncWithSystem: false,
                aliases: aliases,
              ),
            );
        await tester.pumpAndSettle();

        expect(filters(tester), 1, reason: className);
        expect(tester.state(find.byType(_Probe)), same(before));
      }
    });

    testWidgets('at once without a duration', (tester) async {
      const String className = 'bg-[#ff0000] past:grayscale';
      await pump(tester, box(className));
      await pump(tester, box(className, states: {'past'}));

      expect(await pixel(tester), near(54, 54, 54));
    });

    testWidgets('over a duration, under reduced motion too', (tester) async {
      const String className = 'bg-[#ff0000] past:grayscale duration-100';
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      for (final bool reduced in [false, true]) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(reduceMotion: reduced);
        await pump(tester, box(className));
        await tester.pumpAndSettle();
        await pump(tester, box(className, states: {'past'}));
        await tester.pump(const Duration(milliseconds: 50));

        expect(await pixel(tester), near(155, 27, 27), reason: '$reduced');

        await tester.pump(const Duration(milliseconds: 50));
        expect(await pixel(tester), near(54, 54, 54), reason: '$reduced');
      }
    });
  });

  group('grayscale keeps out of', () {
    testWidgets('a theme colour of the same name', (tester) async {
      final WindThemeData theme = WindThemeData(
        syncWithSystem: false,
        colors: {
          'grayscale': const MaterialColor(0xFF888888, {
            100: Color(0xFF888888),
          }),
        },
      );
      for (final String className in [
        'bg-grayscale-100',
        'hover:text-grayscale-100',
        'grayscale-50',
      ]) {
        await pump(tester, box(className), theme: theme);

        expect(find.byType(WindGrayscale), findsNothing, reason: className);
      }

      await pump(tester, box('bg-grayscale-100'), theme: theme);
      final State before = tester.state(find.byType(_Probe));
      await pump(tester, box('bg-red-500'), theme: theme);

      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('the paint of its children while the amount runs', (
      tester,
    ) async {
      const String className = 'past:grayscale duration-100';
      final _CountingPainter painter = _CountingPainter();
      final Widget child = CustomPaint(
        painter: painter,
        child: const SizedBox(width: 40, height: 40),
      );
      await pump(tester, box(className, child: child));
      await pump(tester, box(className, states: {'past'}, child: child));
      await tester.pump(const Duration(milliseconds: 20));
      final int started = painter.paints;
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(painter.paints, started);
      await tester.pumpAndSettle();
      expect(await pixel(tester), near(54, 54, 54));

      await pump(tester, box(className, child: child));
      await tester.pumpAndSettle();
      expect(filters(tester), 0);
      expect(await pixel(tester), near(255, 0, 0));
    });
  });

  group('grayscale leaves the child', () {
    testWidgets('its taps and its semantics', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        int taps = 0;
        await pump(
          tester,
          WDiv(
            className: 'grayscale',
            child: WButton(
              onTap: () => taps++,
              className: 'w-10 h-10',
              semanticLabel: 'Open',
              child: const SizedBox(),
            ),
          ),
        );

        await tester.tap(find.bySemanticsLabel('Open'));
        expect(taps, 1);
      } finally {
        handle.dispose();
      }
    });
  });

  group('grayscale on', () {
    testWidgets('a WButton, held across its states', (tester) async {
      Widget button({required bool disabled}) => WButton(
        onTap: () {},
        disabled: disabled,
        className: 'w-10 h-10 bg-[#ff0000] disabled:grayscale',
        child: const _Probe(),
      );
      await pump(tester, button(disabled: false));
      final State before = tester.state(find.byType(_Probe));
      expect(filters(tester), 0);

      await pump(tester, button(disabled: true));
      expect(await pixel(tester), near(54, 54, 54));
      expect(tester.state(find.byType(_Probe)), same(before));
    });

    testWidgets('a WImage, without mounting the image again', (tester) async {
      final MemoryImage image = MemoryImage(_redPng);
      Widget picture(Set<String> states) => WImage(
        image: image,
        className: 'w-10 h-10 object-fill past:grayscale past:opacity-60',
        states: states,
      );
      await pump(tester, picture(const {}));
      await tester.runAsync(
        () => precacheImage(image, tester.element(find.byType(WImage))),
      );
      await tester.pumpAndSettle();
      final State before = tester.state(find.byType(Image));
      expect(await pixel(tester), near(255, 0, 0));

      await pump(tester, picture({'past'}));
      expect(filters(tester), 1);
      expect(await pixel(tester), near(54, 54, 54, a: 153));
      expect(tester.state(find.byType(Image)), same(before));
    });

    testWidgets('a WSvg, without mounting the picture again', (tester) async {
      Widget svg(Set<String> states) => WSvg.string(
        _blackSvg,
        className: 'w-10 h-10 past:grayscale past:opacity-60 past:duration-100',
        states: states,
      );
      await pump(tester, svg(const {}));
      final Element before = tester.element(find.byType(SvgPicture));

      await pump(tester, svg({'past'}));
      await tester.pumpAndSettle();

      expect(tester.element(find.byType(SvgPicture)), same(before));
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.6,
      );
    });

    testWidgets('the error builder and the placeholder of a WImage', (
      tester,
    ) async {
      const Widget red = ColoredBox(color: Color(0xFFFF0000));
      await pump(
        tester,
        WImage(
          src: 'https://example.com/missing.png',
          className: 'w-10 h-10 grayscale',
          placeholder: red,
          errorBuilder: (_, _, _) => red,
        ),
      );
      await tester.pumpAndSettle();
      expect(await pixel(tester), near(54, 54, 54));

      await pump(
        tester,
        WImage(
          src: 'https://example.com/loading.png',
          className: 'w-10 h-10 grayscale',
          loadingBuilder: (_, _, _) => red,
          errorBuilder: (_, _, _) => red,
        ),
      );
      expect(await pixel(tester), near(54, 54, 54));
    });

    testWidgets('a WSvg, after its tint', (tester) async {
      Widget svg(String classes) =>
          WSvg.string(_blackSvg, className: 'w-10 h-10 $classes');
      await pump(tester, svg('fill-[#ff0000]'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(await pixel(tester), near(255, 0, 0));

      await pump(tester, svg('fill-[#ff0000] grayscale'));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(filters(tester), 1);
      expect(await pixel(tester), near(54, 54, 54));
    });
  });
}
