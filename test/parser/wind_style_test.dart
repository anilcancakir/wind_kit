import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/src/parser/wind_style.dart';

void main() {
  group('WindStyle.copyWith decoration handling', () {
    test('keeps decoration null when neither side sets one', () {
      // A padding/margin/text-only copyWith must not fabricate an empty
      // BoxDecoration; otherwise every such widget wraps a needless Container.
      const style = WindStyle();
      final updated = style.copyWith(padding: const EdgeInsets.all(16));

      expect(updated.padding, isNotNull);
      expect(updated.decoration, isNull);
    });

    test('preserves an existing decoration when copyWith omits it', () {
      const style = WindStyle(decoration: BoxDecoration(color: Colors.red));
      final updated = style.copyWith(width: 100);

      expect(updated.width, 100);
      expect(updated.decoration?.color, Colors.red);
    });

    test('merges an incoming decoration onto the existing one', () {
      const style = WindStyle(decoration: BoxDecoration(color: Colors.red));
      final updated = style.copyWith(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      );

      expect(updated.decoration?.color, Colors.red);
      expect(
        updated.decoration?.borderRadius,
        const BorderRadius.all(Radius.circular(8)),
      );
    });
  });

  group('WindStyle equality and hashCode', () {
    test('two equal styles compare equal and share a hashCode', () {
      const a = WindStyle(mouseCursor: SystemMouseCursors.click);
      const b = WindStyle(mouseCursor: SystemMouseCursors.click);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('a differing mouseCursor breaks equality', () {
      const a = WindStyle(mouseCursor: SystemMouseCursors.click);
      const c = WindStyle(mouseCursor: SystemMouseCursors.text);
      expect(a == c, isFalse);
    });

    test('copyWith carries mouseCursor through', () {
      const base = WindStyle();
      final updated = base.copyWith(mouseCursor: SystemMouseCursors.forbidden);
      expect(updated.mouseCursor, SystemMouseCursors.forbidden);
      expect(updated.toString(), contains('mouseCursor'));
    });

    test('scale takes part in equality, copyWith and toString', () {
      const a = WindStyle(scale: 0.95);
      final b = const WindStyle().copyWith(scale: 0.95);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == const WindStyle(scale: 0.9), isFalse);
      expect(a.copyWith().scale, 0.95);
      expect(a.toString(), contains('scale: 0.95'));
    });

    test('gridColSpan takes part in equality and hashCode (#328)', () {
      const a = WindStyle(gridColSpan: 2);
      const b = WindStyle(gridColSpan: 2);
      const c = WindStyle(gridColSpan: 3);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == c, isFalse);
    });

    test('copyWith carries gridColSpan through to toString (#328)', () {
      final updated = const WindStyle().copyWith(gridColSpan: 4);

      expect(updated.gridColSpan, 4);
      expect(const WindStyle(gridColSpan: 4).copyWith().gridColSpan, 4);
      expect(updated.toString(), contains('gridColSpan: 4'));
    });

    test('a differing letterSpacingUnit breaks equality', () {
      const px = WindStyle(letterSpacing: 1);
      const em = WindStyle(
        letterSpacing: 1,
        letterSpacingUnit: WindLetterSpacingUnit.em,
      );

      expect(px == em, isFalse);
      expect(em.toString(), contains('letterSpacingUnit'));
    });
  });

  group('WindStyle fontFeatures (#378)', () {
    test('toTextStyle carries the features', () {
      const style = WindStyle(fontFeatures: [FontFeature.tabularFigures()]);

      expect(style.toTextStyle().fontFeatures, [
        const FontFeature.tabularFigures(),
      ]);
      expect(const WindStyle().toTextStyle().fontFeatures, isNull);
    });

    test('takes part in equality and hashCode by content', () {
      const a = WindStyle(fontFeatures: [FontFeature.tabularFigures()]);
      final b = WindStyle(fontFeatures: [const FontFeature.tabularFigures()]);
      const c = WindStyle(fontFeatures: [FontFeature.slashedZero()]);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == c, isFalse);
      expect(a == const WindStyle(), isFalse);
    });

    test('copyWith stores the features and the cleared tags unmodifiable', () {
      final style = const WindStyle().copyWith(
        fontFeatures: [const FontFeature.tabularFigures()],
        replacedFontFeatureTags: {'tnum'},
      );

      expect(
        () => style.fontFeatures!.add(const FontFeature.slashedZero()),
        throwsUnsupportedError,
      );
      expect(
        () => style.replacedFontFeatureTags!.add('zero'),
        throwsUnsupportedError,
      );
    });

    test('the cleared tags take part in equality and hashCode', () {
      final a = const WindStyle().copyWith(replacedFontFeatureTags: {'tnum'});
      final b = const WindStyle().copyWith(replacedFontFeatureTags: {'tnum'});
      final c = const WindStyle().copyWith(replacedFontFeatureTags: {'zero'});

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == c, isFalse);
      expect(a.toString(), contains('replacedFontFeatureTags'));
    });

    test('resolveFontFeatures composes inherited, own and explicit by tag', () {
      final style = const WindStyle().copyWith(
        fontFeatures: [const FontFeature.slashedZero()],
        replacedFontFeatureTags: {'zero'},
      );

      expect(
        style.resolveFontFeatures(
          inherited: const [
            FontFeature.tabularFigures(),
            FontFeature('zero', 0),
            FontFeature('ss01'),
          ],
          explicit: const [FontFeature.disable('ss01')],
        ),
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
          const FontFeature.disable('ss01'),
        ]),
      );
    });

    test('toTextStyle composes against the inherited features', () {
      final style = const WindStyle().copyWith(
        fontFeatures: [const FontFeature.slashedZero()],
        replacedFontFeatureTags: {'zero'},
      );

      expect(
        style
            .toTextStyle(
              inheritedFontFeatures: const [FontFeature.tabularFigures()],
            )
            .fontFeatures,
        unorderedEquals([
          const FontFeature.tabularFigures(),
          const FontFeature.slashedZero(),
        ]),
      );
      expect(style.needsInheritedFontFeatures, isTrue);
      expect(const WindStyle().needsInheritedFontFeatures, isFalse);
    });

    test(
      'copyWith keeps and replaces the features and toString shows them',
      () {
        const base = WindStyle(fontFeatures: [FontFeature.tabularFigures()]);

        expect(base.copyWith(fontSize: 12).fontFeatures, [
          const FontFeature.tabularFigures(),
        ]);
        expect(base.copyWith(fontFeatures: const []).fontFeatures, isEmpty);
        expect(base.toString(), contains('fontFeatures'));
      },
    );
  });

  group('WindStyle letter spacing resolution', () {
    test('passes px letter spacing through unchanged', () {
      const style = WindStyle(fontSize: 30, letterSpacing: 1.5);

      expect(style.toTextStyle().letterSpacing, 1.5);
      expect(style.needsInheritedFontSize, isFalse);
    });

    test('resolves em letter spacing against its own font size', () {
      const style = WindStyle(
        fontSize: 14,
        letterSpacing: -0.025,
        letterSpacingUnit: WindLetterSpacingUnit.em,
      );

      expect(
        style.toTextStyle(inheritedFontSize: 40).letterSpacing,
        closeTo(-0.35, 1e-9),
      );
      expect(style.needsInheritedFontSize, isFalse);
    });

    test('resolves em letter spacing against the inherited font size', () {
      const style = WindStyle(
        letterSpacing: 0.025,
        letterSpacingUnit: WindLetterSpacingUnit.em,
      );

      expect(
        style.toTextStyle(inheritedFontSize: 20).letterSpacing,
        closeTo(0.5, 1e-9),
      );
      expect(style.needsInheritedFontSize, isTrue);
    });

    test('resolves em against kDefaultFontSize when no size is known', () {
      const style = WindStyle(
        letterSpacing: 0.1,
        letterSpacingUnit: WindLetterSpacingUnit.em,
      );

      expect(
        style.toTextStyle().letterSpacing,
        closeTo(0.1 * kDefaultFontSize, 1e-9),
      );
    });

    test('copyWith carries the letter spacing unit through', () {
      const base = WindStyle(letterSpacing: 2);
      final updated = base.copyWith(
        letterSpacing: 0.05,
        letterSpacingUnit: WindLetterSpacingUnit.em,
      );

      expect(updated.letterSpacing, 0.05);
      expect(updated.letterSpacingUnit, WindLetterSpacingUnit.em);
      expect(
        base.copyWith(width: 1).letterSpacingUnit,
        WindLetterSpacingUnit.px,
      );
    });
  });

  group('WindStyle percentage padding and offsets (#380)', () {
    const WindStyle percent = WindStyle(
      padding: EdgeInsets.only(top: 16),
      paddingFraction: EdgeInsets.only(left: 0.1, right: 0.05),
      positionLeftFraction: 0.5,
    );

    test('resolvePercentPadding folds the fractions of the width in', () {
      final WindStyle resolved = percent.resolvePercentPadding(400);

      expect(
        resolved.padding,
        const EdgeInsets.only(top: 16, left: 40, right: 20),
      );
      expect(resolved.paddingFraction, isNull);
    });

    test('a new padding replaces the percentage part too', () {
      final WindStyle updated = percent.copyWith(
        padding: const EdgeInsets.all(8),
      );

      expect(updated.padding, const EdgeInsets.all(8));
      expect(updated.paddingFraction, isNull);
      expect(percent.copyWith(width: 1).paddingFraction, isNotNull);
    });

    test('a side takes either a length or a fraction', () {
      final WindStyle length = percent.copyWith(positionLeft: 4);
      final WindStyle fraction = length.copyWith(positionLeftFraction: 0.2);

      expect(length.positionLeftFraction, isNull);
      expect(length.hasPositionFraction, isFalse);
      expect(fraction.positionLeft, isNull);
      expect(fraction.positionLeftFraction, 0.2);
    });

    test('equality, hashCode and toString carry the fractions', () {
      const WindStyle same = WindStyle(
        padding: EdgeInsets.only(top: 16),
        paddingFraction: EdgeInsets.only(left: 0.1, right: 0.05),
        positionLeftFraction: 0.5,
      );

      expect(percent, same);
      expect(percent.hashCode, same.hashCode);
      expect(percent == const WindStyle(positionTopFraction: 0.5), isFalse);
      expect(percent.toString(), contains('positionLeftFraction: 0.5'));
      expect(percent.toString(), contains('paddingFraction:'));
    });
  });

  group('WindStyle percentage limits (#499)', () {
    const WindStyle limits = WindStyle(
      constraints: BoxConstraints(minWidth: 200),
      maxWidthFraction: 0.5,
      maxHeightFraction: 0.25,
    );

    test('resolvePercentLimits takes a share of each bounded axis', () {
      final WindStyle resolved = limits.resolvePercentLimits(
        300,
        double.infinity,
      );

      // The pixel minimum is above the resolved maximum and wins.
      expect(
        resolved.constraints,
        const BoxConstraints(minWidth: 200, maxWidth: 200),
      );
      expect(resolved.maxWidthFraction, isNull);
      expect(resolved.maxHeightFraction, isNull);
    });

    test('new limits replace the fractions too', () {
      final WindStyle updated = limits.copyWith(
        constraints: const BoxConstraints(maxWidth: 100),
      );

      expect(updated.maxWidthFraction, isNull);
      expect(updated.maxHeightFraction, isNull);
      expect(limits.copyWith(width: 1).maxWidthFraction, 0.5);
    });

    test('equality, hashCode and toString carry the fractions', () {
      const WindStyle same = WindStyle(
        constraints: BoxConstraints(minWidth: 200),
        maxWidthFraction: 0.5,
        maxHeightFraction: 0.25,
      );

      expect(limits, same);
      expect(limits.hashCode, same.hashCode);
      for (final WindStyle other in const [
        WindStyle(minWidthFraction: 0.5),
        WindStyle(maxWidthFraction: 0.5),
        WindStyle(minHeightFraction: 0.5),
        WindStyle(maxHeightFraction: 0.5),
      ]) {
        expect(other == const WindStyle(), isFalse);
        expect(other.hasPercentLimit, isTrue);
      }
      expect(limits.toString(), contains('maxWidthFraction: 0.5'));
      expect(limits.toString(), contains('maxHeightFraction: 0.25'));
    });
  });
}
