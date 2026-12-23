import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Gradients compared by the pixels they paint, against the CSS definition.
void main() {
  setUp(WindParser.clearCache);

  const Color red = Color(0xFFFF0000);
  const Color blue = Color(0xFF0000FF);
  const Color green = Color(0xFF00FF00);

  Widget wrapWithTheme(
    Widget child, {
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      home: WindTheme(
        data: WindThemeData(brightness: brightness, syncWithSystem: false),
        child: Center(child: RepaintBoundary(child: child)),
      ),
    );
  }

  /// Paints [className] on a [width] x [height] box and returns the colour of
  /// the pixel at an offset.
  Future<Color Function(double x, double y)> paint(
    WidgetTester tester,
    String className, {
    int width = 200,
    int height = 100,
    Brightness brightness = Brightness.light,
    Set<String> states = const {},
    Duration? into,
  }) async {
    await tester.pumpWidget(
      wrapWithTheme(
        WDiv(
          className: 'w-[${width}px] h-[${height}px] $className',
          states: states,
        ),
        brightness: brightness,
      ),
    );

    if (into != null) await tester.pump(into);

    final RenderRepaintBoundary boundary = tester.renderObject(
      find
          .ancestor(
            of: find.byType(WDiv),
            matching: find.byType(RepaintBoundary),
          )
          .first,
    );
    final ByteData bytes = (await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage();
      expect((image.width, image.height), (width, height));
      final ByteData? data = await image.toByteData();
      image.dispose();

      return data!;
    }))!;

    return (double x, double y) {
      final int offset = (y.floor() * width + x.floor()) * 4;

      return Color.fromARGB(
        bytes.getUint8(offset + 3),
        bytes.getUint8(offset),
        bytes.getUint8(offset + 1),
        bytes.getUint8(offset + 2),
      );
    };
  }

  void expectColor(Color actual, Color expected, {String? reason}) {
    for (final (double a, double b) in [
      (actual.a, expected.a),
      (actual.r, expected.r),
      (actual.g, expected.g),
      (actual.b, expected.b),
    ]) {
      expect(a, closeTo(b, 0.02), reason: '$reason: $actual, not $expected');
    }
  }

  group('Stop positions', () {
    testWidgets('each stop sits where its position puts it', (tester) async {
      final at = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-10% '
        'via-[#00ff00] via-[62%] to-[#0000ff] to-90%',
      );

      expectColor(at(5, 50), red, reason: 'before from');
      expectColor(at(20, 50), red, reason: 'from at 10%');
      expectColor(at(72, 50), Color.lerp(red, green, 0.5)!, reason: '36%');
      expectColor(at(124, 50), green, reason: 'via at 62%');
      expectColor(at(152, 50), Color.lerp(green, blue, 0.5)!, reason: '76%');
      expectColor(at(190, 50), blue, reason: 'after to');
    });

    testWidgets('a scrim holds clear and then closes', (tester) async {
      final at = await paint(
        tester,
        'bg-gradient-to-t from-black from-10% via-black/60 via-40% '
        'to-transparent',
      );

      expectColor(at(100, 95), Colors.black, reason: 'solid foot');
      expect(at(100, 60).a, closeTo(0.6, 0.02));
      expect(at(100, 30).a, closeTo(0.3, 0.02));
    });

    testWidgets('dark: and state prefixes reach a position', (tester) async {
      const String classes =
          'bg-gradient-to-r from-[#ff0000] to-[#0000ff] '
          'from-50% dark:from-80% selected:from-0%';

      final light = await paint(tester, classes);
      expectColor(light(98, 50), red, reason: 'light holds to 50%');
      expectColor(light(150, 50), Color.lerp(red, blue, 0.5)!, reason: '75%');

      final dark = await paint(tester, classes, brightness: Brightness.dark);
      expectColor(dark(155, 50), red, reason: 'dark holds to 80%');

      final selected = await paint(tester, classes, states: {'selected'});
      expectColor(selected(100, 50), Color.lerp(red, blue, 0.5)!);
    });

    testWidgets('positions out of order make a hard edge, as in CSS', (
      tester,
    ) async {
      final at = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-60% to-[#0000ff] to-20%',
      );

      expectColor(at(118, 50), red, reason: 'before the edge');
      expectColor(at(122, 50), blue, reason: 'after the edge');
    });

    testWidgets('a stop outside 0 to 100 is cut off by the box', (
      tester,
    ) async {
      final wide = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-[-50%] to-[#0000ff] to-150%',
      );
      // The ramp runs from -100 to 300 px, so the box shows its middle half.
      for (final double x in [0, 50, 100, 150, 199]) {
        expectColor(
          wide(x, 50),
          Color.lerp(red, blue, (x + 100) / 400)!,
          reason: '$x px',
        );
      }

      final before = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-[-50%] to-[#0000ff] to-[-10%]',
      );
      expectColor(before(1, 50), blue, reason: 'all stops before the box');

      final after = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-110% to-[#0000ff] to-150%',
      );
      expectColor(after(199, 50), red, reason: 'all stops after the box');

      final edge = await paint(
        tester,
        'bg-gradient-to-r from-[#ff0000] from-[-100%] '
        'via-[#00ff00] via-100% to-[#0000ff]',
      );
      expectColor(edge(199, 50), green, reason: 'a stop at exactly 100%');
      expectColor(edge(1, 50), Color.lerp(red, green, 0.5)!, reason: 'half');
    });
  });

  group('Transitions', () {
    testWidgets('a radial centre stays put and then switches', (tester) async {
      const String classes =
          'duration-1000 ease-linear bg-radial-[at_10%_20%] '
          'selected:bg-radial-[at_90%_80%] from-[#ff0000] to-[#0000ff]';

      await paint(tester, classes);
      final early = await paint(
        tester,
        classes,
        states: {'selected'},
        into: const Duration(milliseconds: 400),
      );
      expectColor(early(20, 20), red, reason: 'still at the old centre');

      final late = await paint(
        tester,
        classes,
        states: {'selected'},
        into: const Duration(milliseconds: 200),
      );
      expectColor(late(180, 80), red, reason: 'at the new centre');
    });

    testWidgets('a hard edge holds for the whole transition', (tester) async {
      const String classes =
          'duration-1000 ease-linear bg-gradient-to-r from-[#ff0000] from-50% '
          'to-[#0000ff] to-50% selected:to-[#00ff00]';

      await paint(tester, classes);
      final at = await paint(
        tester,
        classes,
        states: {'selected'},
        into: const Duration(milliseconds: 500),
      );
      expectColor(at(97, 50), red, reason: 'before the edge');
      expectColor(at(102, 50), Color.lerp(blue, green, 0.5)!, reason: 'after');
    });
  });

  group('Free angle', () {
    /// The share of the CSS gradient line at a point: 0deg points up, angles
    /// run clockwise, and the line is |w sin| + |h cos| long.
    double cssShare(double degrees, Size size, Offset point) {
      final double angle = degrees * math.pi / 180;
      final double length =
          (size.width * math.sin(angle)).abs() +
          (size.height * math.cos(angle)).abs();
      final Offset fromCentre = point - size.center(Offset.zero);
      final double along =
          fromCentre.dx * math.sin(angle) - fromCentre.dy * math.cos(angle);

      return 0.5 + along / length;
    }

    for (final double degrees in [0, 45, 90, 105, 225, -30]) {
      testWidgets('${degrees}deg matches CSS on a wide box', (tester) async {
        final at = await paint(
          tester,
          'bg-linear-[${degrees}deg] from-[#ff0000] to-[#0000ff]',
          width: 300,
          height: 60,
        );

        for (final Offset point in const [
          Offset(1.5, 1.5),
          Offset(298.5, 1.5),
          Offset(60.5, 45.5),
          Offset(150.5, 30.5),
          Offset(240.5, 10.5),
          Offset(298.5, 58.5),
        ]) {
          expectColor(
            at(point.dx, point.dy),
            Color.lerp(
              red,
              blue,
              cssShare(degrees, const Size(300, 60), point),
            )!,
            reason: '$degrees deg at $point',
          );
        }
      });
    }

    testWidgets('takes stop positions', (tester) async {
      final at = await paint(
        tester,
        'bg-linear-[90deg] from-[#ff0000] from-25% to-[#0000ff] to-75%',
      );

      expectColor(at(45, 50), red);
      expectColor(at(100, 50), Color.lerp(red, blue, 0.5)!);
      expectColor(at(155, 50), blue);
    });
  });

  group('Radial', () {
    /// CSS's default: an ellipse that passes through the farthest corner with
    /// the proportions of the one that touches the farthest sides.
    double cssShare(Offset centre, Size size, Offset point) {
      final double rx =
          math.sqrt2 * math.max(centre.dx, size.width - centre.dx);
      final double ry =
          math.sqrt2 * math.max(centre.dy, size.height - centre.dy);

      return Offset(
        (point.dx - centre.dx) / rx,
        (point.dy - centre.dy) / ry,
      ).distance;
    }

    for (final (String shape, Offset centre) in const [
      ('bg-radial', Offset(150, 30)),
      ('bg-radial-[at_50%_30%]', Offset(150, 18)),
      ('bg-radial-[at_10%_120%]', Offset(30, 72)),
    ]) {
      testWidgets('$shape matches CSS on a wide box', (tester) async {
        final at = await paint(
          tester,
          '$shape from-[#ff0000] to-[#0000ff]',
          width: 300,
          height: 60,
        );

        for (final Offset point in const [
          Offset(1.5, 1.5),
          Offset(150.5, 18.5),
          Offset(150.5, 58.5),
          Offset(220.5, 40.5),
          Offset(298.5, 58.5),
        ]) {
          expectColor(
            at(point.dx, point.dy),
            Color.lerp(
              red,
              blue,
              cssShare(centre, const Size(300, 60), point),
            )!,
            reason: '$shape at $point',
          );
        }
      });
    }
  });

  testWidgets('an empty box paints no gradient and does not throw', (
    tester,
  ) async {
    for (final String shape in ['bg-linear-[105deg]', 'bg-radial']) {
      await tester.pumpWidget(
        wrapWithTheme(
          WDiv(className: 'w-[200px] h-0 $shape from-red-500 to-blue-500'),
        ),
      );
      expect(tester.takeException(), isNull, reason: shape);
    }
  });
}
