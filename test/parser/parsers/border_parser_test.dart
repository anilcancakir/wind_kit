import 'dart:ui' show PathMetric;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/parsers/border_parser.dart';
import 'package:wind_kit/src/parser/wind_context.dart';
import 'package:wind_kit/src/parser/wind_style.dart';
import 'package:wind_kit/src/theme/wind_theme_data.dart';
import 'package:wind_kit/src/utils/color_utils.dart';

void main() {
  late BorderParser parser;
  late WindContext context;

  setUp(() {
    parser = const BorderParser();
    context = WindContext(
      theme: WindThemeData(),
      screenWidth: 800,
      screenHeight: 600,
      activeBreakpoint: 'md',
      platform: 'web',
      isMobile: false,
    );
  });

  group('BorderParser', () {
    group('canParse', () {
      test('returns true for border classes', () {
        expect(parser.canParse('border'), isTrue);
        expect(parser.canParse('border-2'), isTrue);
        expect(parser.canParse('border-t'), isTrue);
        expect(parser.canParse('border-red-500'), isTrue);
      });

      test('returns true for rounded classes', () {
        expect(parser.canParse('rounded'), isTrue);
        expect(parser.canParse('rounded-lg'), isTrue);
        expect(parser.canParse('rounded-full'), isTrue);
        expect(parser.canParse('rounded-tl'), isTrue);
      });

      test('returns false for non-border classes', () {
        expect(parser.canParse('bg-red-500'), isFalse);
        expect(parser.canParse('text-lg'), isFalse);
        expect(parser.canParse('p-4'), isFalse);
      });
    });

    group('border width', () {
      test('parses uniform border width', () {
        final result = parser.parse(const WindStyle(), ['border'], context);

        expect(result.decoration?.border, isNotNull);
        final border = result.decoration!.border as Border;
        expect(border.top.width, 1.0);
      });

      test('parses border-2', () {
        final result = parser.parse(const WindStyle(), ['border-2'], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 2.0);
      });

      test('parses border-4', () {
        final result = parser.parse(const WindStyle(), ['border-4'], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 4.0);
      });

      test('border-0 takes away the border a class before it set', () {
        for (final List<String> classes in const [
          ['border', 'border-gray-200', 'border-0'],
          ['border-2', 'border-[0px]'],
          ['border-dashed', 'border-0'],
          ['border', 'border-dotted', 'border-0'],
        ]) {
          final BoxBorder border = parser
              .parse(const WindStyle(), classes, context)
              .decoration!
              .border!;

          expect(border.top.style, BorderStyle.none, reason: '$classes');
          expect(border.bottom.style, BorderStyle.none, reason: '$classes');
        }
      });

      test('a width after border-0 draws again', () {
        final border =
            parser
                    .parse(const WindStyle(), ['border-0', 'border-2'], context)
                    .decoration!
                    .border!
                as Border;

        expect(border.top.width, 2);
        expect(border.top.style, BorderStyle.solid);
      });

      test('parses border-0 (zero width border)', () {
        final result = parser.parse(const WindStyle(), ['border-0'], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 0.0);
        for (final BorderSide side in [
          border.top,
          border.right,
          border.bottom,
          border.left,
        ]) {
          // A solid side of width 0 is painted as a hairline.
          expect(side.style, BorderStyle.none);
        }
        expect(result.decoration?.border, isNotNull);
      });
    });

    group('directional borders', () {
      test('parses border-t', () {
        final result = parser.parse(const WindStyle(), ['border-t'], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 1.0);
        expect(border.right, BorderSide.none);
        expect(border.bottom, BorderSide.none);
        expect(border.left, BorderSide.none);
      });

      test('parses border-b-2', () {
        final result = parser.parse(const WindStyle(), ['border-b-2'], context);

        final border = result.decoration!.border as Border;
        expect(border.bottom.width, 2.0);
        expect(border.top, BorderSide.none);
      });
    });

    group('border color', () {
      test('parses theme color', () {
        final result = parser.parse(const WindStyle(), [
          'border',
          'border-red-500',
        ], context);

        final border = result.decoration!.border as Border;
        expect(border.top.color, context.theme.getColor('red', 500));
      });

      test('parses theme color with opacity', () {
        final result = parser.parse(const WindStyle(), [
          'border',
          'border-red-500/50',
        ], context);

        final border = result.decoration!.border as Border;
        final expectedColor = applyOpacity(
          context.theme.getColor('red', 500)!,
          0.5,
        );
        expect(border.top.color.toARGB32(), expectedColor.toARGB32());
      });

      test('parses arbitrary hex color', () {
        final result = parser.parse(const WindStyle(), [
          'border',
          'border-[#FF5733]',
        ], context);

        final border = result.decoration!.border as Border;
        expect(border.top.color, const Color(0xFFFF5733));
      });

      test('resolves border-transparent to a fully transparent color', () {
        final result = parser.parse(const WindStyle(), [
          'border',
          'border-primary',
          'border-transparent',
        ], context);

        final border = result.decoration!.border as Border;
        expect(border.top.color, const Color(0x00000000));
      });
    });

    group('border radius', () {
      test('parses rounded', () {
        final result = parser.parse(const WindStyle(), ['rounded'], context);

        expect(result.decoration?.borderRadius, isNotNull);
        expect(result.decoration!.borderRadius, BorderRadius.circular(4.0));
      });

      test('parses rounded-lg', () {
        final result = parser.parse(const WindStyle(), ['rounded-lg'], context);

        expect(result.decoration!.borderRadius, BorderRadius.circular(8.0));
      });

      test('parses rounded-full', () {
        final result = parser.parse(const WindStyle(), [
          'rounded-full',
        ], context);

        expect(result.decoration!.borderRadius, BorderRadius.circular(9999.0));
      });

      test('parses rounded-none', () {
        final result = parser.parse(const WindStyle(), [
          'rounded-none',
        ], context);

        expect(result.decoration!.borderRadius, BorderRadius.circular(0.0));
      });
    });

    group('directional radius', () {
      test('parses rounded-t', () {
        final result = parser.parse(const WindStyle(), ['rounded-t'], context);

        expect(
          result.decoration!.borderRadius,
          const BorderRadius.only(
            topLeft: Radius.circular(4.0),
            topRight: Radius.circular(4.0),
          ),
        );
      });

      test('parses rounded-tl-lg', () {
        final result = parser.parse(const WindStyle(), [
          'rounded-tl-lg',
        ], context);

        expect(
          result.decoration!.borderRadius,
          const BorderRadius.only(topLeft: Radius.circular(8.0)),
        );
      });
    });

    group('arbitrary radius', () {
      BorderRadiusGeometry? radiusOf(List<String> classes) {
        return parser
            .parse(const WindStyle(), classes, context)
            .decoration
            ?.borderRadius;
      }

      test('reads pixels with or without the px suffix', () {
        expect(radiusOf(['rounded-[6px]']), BorderRadius.circular(6));
        expect(radiusOf(['rounded-[6]']), BorderRadius.circular(6));
      });

      test('reads decimals', () {
        expect(radiusOf(['rounded-[4.5px]']), BorderRadius.circular(4.5));
        expect(radiusOf(['rounded-[.5]']), BorderRadius.circular(0.5));
      });

      test('rounds the named side or corner only', () {
        const Radius six = Radius.circular(6);
        const Map<String, BorderRadius> expected = {
          't': BorderRadius.only(topLeft: six, topRight: six),
          'r': BorderRadius.only(topRight: six, bottomRight: six),
          'b': BorderRadius.only(bottomLeft: six, bottomRight: six),
          'l': BorderRadius.only(topLeft: six, bottomLeft: six),
          'tl': BorderRadius.only(topLeft: six),
          'tr': BorderRadius.only(topRight: six),
          'bl': BorderRadius.only(bottomLeft: six),
          'br': BorderRadius.only(bottomRight: six),
        };

        for (final MapEntry<String, BorderRadius> entry in expected.entries) {
          expect(
            radiusOf(['rounded-${entry.key}-[6px]']),
            entry.value,
            reason: 'rounded-${entry.key}-[6px]',
          );
          expect(
            radiusOf(['rounded-${entry.key}-[6]']),
            entry.value,
            reason: 'rounded-${entry.key}-[6]',
          );
        }
      });

      test('the last of a preset and an arbitrary class wins', () {
        expect(
          radiusOf(['rounded-lg', 'rounded-[6px]']),
          BorderRadius.circular(6),
        );
        expect(
          radiusOf(['rounded-[6px]', 'rounded-lg']),
          BorderRadius.circular(8),
        );
      });

      test('a directional class keeps the uniform radius elsewhere', () {
        expect(
          radiusOf(['rounded-[18px]', 'rounded-br-[4px]']),
          const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          ),
        );
        expect(
          radiusOf(['rounded-lg', 'rounded-t-none']),
          const BorderRadius.vertical(bottom: Radius.circular(8)),
        );
        expect(
          radiusOf(['rounded-lg', 'rounded-t-none', 'rounded-tl-[6px]']),
          const BorderRadius.only(
            topLeft: Radius.circular(6),
            bottomLeft: Radius.circular(8),
            bottomRight: Radius.circular(8),
          ),
        );
      });

      test('a uniform class after a directional one sets every corner', () {
        expect(
          radiusOf(['rounded-br-[4px]', 'rounded-[18px]']),
          BorderRadius.circular(18),
        );
        expect(
          radiusOf(['rounded-t-lg', 'rounded-[6px]']),
          BorderRadius.circular(6),
        );
        expect(
          radiusOf(['rounded-tl-[6px]', 'rounded-br-lg']),
          const BorderRadius.only(
            topLeft: Radius.circular(6),
            bottomRight: Radius.circular(8),
          ),
        );
      });

      test('drops a value that is not a pixel length', () {
        const List<String> invalid = [
          '[abc]',
          '[50%]',
          '[-4px]',
          '[-4]',
          '[]',
          '[5.]',
          '[1.2.3]',
          '[4rem]',
        ];

        for (final String value in invalid) {
          expect(radiusOf(['rounded-$value']), isNull, reason: value);
          expect(radiusOf(['rounded-t-$value']), isNull, reason: value);
          expect(
            radiusOf(['rounded-lg', 'rounded-$value']),
            BorderRadius.circular(8),
            reason: value,
          );
        }
      });
    });

    group('last class wins', () {
      test('later border width overrides earlier', () {
        final result = parser.parse(const WindStyle(), [
          'border-2',
          'border-4',
        ], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 4.0);
      });

      test('later radius overrides earlier', () {
        final result = parser.parse(const WindStyle(), [
          'rounded-sm',
          'rounded-xl',
        ], context);

        expect(result.decoration!.borderRadius, BorderRadius.circular(12.0));
      });

      test('directional border overrides uniform border', () {
        // border-2 border-t-4 should result in only top border
        final result = parser.parse(const WindStyle(), [
          'border-2',
          'border-t-4',
        ], context);

        final border = result.decoration!.border as Border;
        expect(border.top.width, 4.0);
        expect(border.right, BorderSide.none);
        expect(border.bottom, BorderSide.none);
        expect(border.left, BorderSide.none);
      });

      test('directional radius overrides the uniform one on its corners', () {
        final result = parser.parse(const WindStyle(), [
          'rounded-lg',
          'rounded-t-sm',
        ], context);

        expect(
          result.decoration!.borderRadius,
          const BorderRadius.only(
            topLeft: Radius.circular(2.0),
            topRight: Radius.circular(2.0),
            bottomLeft: Radius.circular(8.0),
            bottomRight: Radius.circular(8.0),
          ),
        );
      });
    });

    group('border style', () {
      const Rect box = Rect.fromLTWH(0, 0, 120, 80);

      BoxBorder borderOf(List<String> classes) {
        return parser
            .parse(const WindStyle(), classes, context)
            .decoration!
            .border!;
      }

      List<Invocation> paintCalls(
        BoxBorder border, {
        Rect rect = box,
        BoxShape shape = BoxShape.rectangle,
        BorderRadius? borderRadius,
      }) {
        final canvas = TestRecordingCanvas();
        border.paint(
          canvas,
          rect,
          textDirection: TextDirection.ltr,
          shape: shape,
          borderRadius: borderRadius,
        );

        return canvas.invocations
            .map((RecordedInvocation call) => call.invocation)
            .toList();
      }

      Iterable<PathMetric> contoursOf(Invocation drawPath) {
        return (drawPath.positionalArguments[0] as Path).computeMetrics();
      }

      Paint paintOf(Invocation drawPath) {
        return drawPath.positionalArguments[1] as Paint;
      }

      test('border alone stays a solid Border', () {
        expect(borderOf(['border']).runtimeType, Border);
        expect(borderOf(['border-2', 'rounded-lg']).runtimeType, Border);
      });

      test('border-solid after border-dashed switches back to Border', () {
        final border = borderOf(['border-2', 'border-dashed', 'border-solid']);

        expect(border.runtimeType, Border);
        expect(border.top.width, 2.0);
      });

      test('border-dashed keeps the width, colour and insets', () {
        final border = borderOf([
          'border-2',
          'border-dashed',
          'border-red-500',
          'rounded-lg',
        ]);

        expect(border, isNot(isA<Border>()));
        expect(border.isUniform, isTrue);
        expect(border.top.width, 2.0);
        expect(border.top.color, context.theme.getColor('red', 500));
        expect(border.dimensions, const EdgeInsets.all(2));
      });

      test('border-dashed on border-2 rounded-lg is not drawn solid', () {
        final result = parser.parse(const WindStyle(), [
          'border-2',
          'border-dashed',
          'rounded-lg',
        ], context);
        final calls = paintCalls(
          result.decoration!.border!,
          borderRadius: result.decoration!.borderRadius as BorderRadius,
        );

        expect(calls.map((Invocation call) => call.memberName), [#drawPath]);
        final paint = paintOf(calls.single);
        expect(paint.style, PaintingStyle.stroke);
        expect(paint.strokeWidth, 2.0);
        expect(paint.strokeCap, StrokeCap.butt);
        // A 120x80 box at width 2 dashes every 12 px: about 30 dashes.
        final dashes = contoursOf(calls.single).toList();
        expect(dashes.length, inInclusiveRange(25, 35));
        for (final PathMetric dash in dashes) {
          expect(dash.length, closeTo(6, 1));
        }
      });

      test('border-dashed follows the rounded outline', () {
        final calls = paintCalls(
          borderOf(['border-2', 'border-dashed']),
          borderRadius: BorderRadius.circular(16),
        );
        final Rect bounds = (calls.single.positionalArguments[0] as Path)
            .getBounds();

        // The stroke centre runs one half width inside the box.
        expect(bounds.left, closeTo(1, 0.5));
        expect(bounds.top, closeTo(1, 0.5));
        expect(bounds.right, closeTo(119, 0.5));
        expect(bounds.bottom, closeTo(79, 0.5));
        // No dash reaches the corner the radius cuts off.
        final Path dashes = calls.single.positionalArguments[0] as Path;
        expect(dashes.contains(const Offset(1.5, 1.5)), isFalse);
      });

      test('border-dotted draws round dots one width apart', () {
        final calls = paintCalls(borderOf(['border-4', 'border-dotted']));

        expect(calls.map((Invocation call) => call.memberName), [#drawPath]);
        expect(paintOf(calls.single).style, PaintingStyle.fill);
        final dots = contoursOf(calls.single).toList();
        // Perimeter of the centre line 2 * (116 + 76) = 384, one dot every 8.
        expect(dots.length, 48);
        for (final PathMetric dot in dots) {
          final Rect bounds = dot.extractPath(0, dot.length).getBounds();
          expect(dot.isClosed, isTrue);
          expect(bounds.width, closeTo(4, 0.05));
          expect(bounds.height, closeTo(4, 0.05));
        }
      });

      test('a later border-dotted wins over border-dashed', () {
        final dotted = borderOf(['border', 'border-dashed', 'border-dotted']);
        final calls = paintCalls(dotted);

        expect(paintOf(calls.single).style, PaintingStyle.fill);
      });

      test('border-none after border-dashed draws nothing', () {
        final border = borderOf(['border-2', 'border-dashed', 'border-none']);

        expect(border.runtimeType, Border);
        expect(paintCalls(border), isEmpty);
      });

      test('a circle shape dashes the circle', () {
        final calls = paintCalls(
          borderOf(['border-2', 'border-dashed']),
          rect: const Rect.fromLTWH(0, 0, 80, 80),
          shape: BoxShape.circle,
        );
        final Rect bounds = (calls.single.positionalArguments[0] as Path)
            .getBounds();

        expect(bounds.width, closeTo(78, 0.5));
        expect(bounds.height, closeTo(78, 0.5));
      });

      test('per-side widths dash each side with its own width', () {
        final border = borderOf(['border-b-4', 'border-t', 'border-dashed']);

        expect(border.isUniform, isFalse);
        expect(border.dimensions, const EdgeInsets.fromLTRB(0, 1, 0, 4));
        final calls = paintCalls(border);
        final widths = calls
            .map((Invocation call) => paintOf(call).strokeWidth)
            .toList();
        expect(widths, [1.0, 4.0]);
      });

      test('a rounded per-side border leaves the corners to the radius', () {
        final calls = paintCalls(
          borderOf(['border-b-2', 'border-dashed']),
          borderRadius: BorderRadius.circular(10),
        );
        final Rect bounds = (calls.single.positionalArguments[0] as Path)
            .getBounds();

        expect(bounds.left, closeTo(10, 0.01));
        expect(bounds.right, closeTo(110, 0.01));
      });

      // The union of every drawn path's bounds, empty when nothing is drawn.
      Rect paintedBounds(List<Invocation> calls) {
        return calls
            .map(
              (Invocation call) =>
                  (call.positionalArguments[0] as Path).getBounds(),
            )
            .fold(Rect.zero, (Rect all, Rect next) {
              return all.isEmpty ? next : all.expandToInclude(next);
            });
      }

      // The stroke may reach half a width past its centre line, which the box
      // still contains; a little slack covers curve bounds.
      void expectInside(Rect painted, Rect box) {
        expect(painted.left, greaterThanOrEqualTo(box.left - 0.5));
        expect(painted.top, greaterThanOrEqualTo(box.top - 0.5));
        expect(painted.right, lessThanOrEqualTo(box.right + 0.5));
        expect(painted.bottom, lessThanOrEqualTo(box.bottom + 0.5));
      }

      test('a per-side rounded-full border stays inside a wide box', () {
        const Rect wide = Rect.fromLTWH(0, 0, 80, 40);
        final result = parser.parse(const WindStyle(), [
          'border-b-2',
          'border-dashed',
          'rounded-full',
        ], context);
        final calls = paintCalls(
          result.decoration!.border!,
          rect: wide,
          borderRadius: result.decoration!.borderRadius as BorderRadius,
        );

        // The radii shrink to 20 to fit the 40 px height, as Flutter's own
        // RRect does, so the bottom run spans 20 to 60.
        final Rect painted = paintedBounds(calls);
        expectInside(painted, wide);
        expect(painted.left, closeTo(20, 0.01));
        expect(painted.right, closeTo(60, 0.01));
      });

      test('a per-side border whose radii fill the side draws no run', () {
        const Rect square = Rect.fromLTWH(0, 0, 32, 32);
        final result = parser.parse(const WindStyle(), [
          'border-b-2',
          'border-dashed',
          'rounded-3xl',
        ], context);

        // 24 px corners on a 32 px side scale to 16 and meet in the middle.
        expect(
          paintCalls(
            result.decoration!.border!,
            rect: square,
            borderRadius: result.decoration!.borderRadius as BorderRadius,
          ),
          isEmpty,
        );
      });

      test('a uniform rounded-full border stays inside a wide box', () {
        const Rect wide = Rect.fromLTWH(0, 0, 80, 40);
        final result = parser.parse(const WindStyle(), [
          'border-2',
          'border-dashed',
          'rounded-full',
        ], context);
        final calls = paintCalls(
          result.decoration!.border!,
          rect: wide,
          borderRadius: result.decoration!.borderRadius as BorderRadius,
        );

        expect(calls, hasLength(1));
        expectInside(paintedBounds(calls), wide);
      });

      test('a per-side run shorter than path precision does not throw', () {
        // 1e-9 px of straight edge between two 10 px corners.
        const Rect sliver = Rect.fromLTWH(0, 0, 20.000000001, 40);

        expect(
          () => paintCalls(
            borderOf(['border-b-2', 'border-dashed']),
            rect: sliver,
            borderRadius: BorderRadius.circular(10),
          ),
          returnsNormally,
        );
      });

      test('a per-side dotted border draws dots on that side only', () {
        final calls = paintCalls(borderOf(['border-l-2', 'border-dotted']));
        final Rect bounds = (calls.single.positionalArguments[0] as Path)
            .getBounds();

        expect(paintOf(calls.single).style, PaintingStyle.fill);
        expect(bounds.left, closeTo(0, 0.01));
        expect(bounds.right, closeTo(2, 0.01));
      });

      test('a zero width dashed border draws nothing', () {
        expect(paintCalls(borderOf(['border-0', 'border-dashed'])), isEmpty);
      });

      test('a transition between two dashed borders stays dashed', () {
        final from = borderOf(['border', 'border-dashed', 'border-red-500']);
        final to = borderOf(['border-4', 'border-dashed', 'border-blue-500']);

        final mid = BoxBorder.lerp(from, to, 0.5)!;
        expect(mid, isNot(isA<Border>()));
        expect(mid.top.width, 2.5);
        expect(BoxBorder.lerp(null, to, 0.5)!.top.width, 2.0);
        expect(BoxBorder.lerp(from, null, 0.5)!.top.width, 0.5);
        expect(to.scale(0.5), BoxBorder.lerp(null, to, 0.5));
      });

      test('a dashed to dotted transition swaps at the midpoint', () {
        final dashed = borderOf(['border-2', 'border-dashed']);
        final dotted = borderOf(['border-2', 'border-dotted']);

        expect(BoxBorder.lerp(dashed, dotted, 0.4), dashed);
        expect(BoxBorder.lerp(dashed, dotted, 0.6), dotted);
        expect(
          BoxBorder.lerp(dashed, borderOf(['border-2']), 0.6).runtimeType,
          Border,
        );
      });

      test('equal classes give equal borders', () {
        final a = borderOf(['border-2', 'border-dashed']);
        final b = borderOf(['border-2', 'border-dashed']);

        expect(a, b);
        expect(a.hashCode, b.hashCode);
        expect(a, isNot(borderOf(['border-2', 'border-dotted'])));
        expect(a.toString(), contains('dashed'));
      });
    });

    group('integration with background', () {
      test('preserves existing background color', () {
        final existingStyle = const WindStyle().copyWith(
          decoration: const BoxDecoration(color: Colors.blue),
        );

        final result = parser.parse(existingStyle, [
          'border-2',
          'rounded-lg',
        ], context);

        expect(result.decoration!.color, Colors.blue);
        expect(result.decoration!.border, isNotNull);
        expect(result.decoration!.borderRadius, isNotNull);
      });
    });
  });
}
