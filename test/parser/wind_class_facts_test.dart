import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wind_kit/src/parser/wind_class_facts.dart';
import 'package:wind_kit/src/parser/wind_parser.dart';

void main() {
  setUp(WindParser.clearCache);

  WindClassFacts of(String className) => WindClassFacts.of(className);

  test('a className is read once', () {
    final WindClassFacts first = of('flex w-full');

    expect(identical(of('flex w-full'), first), isTrue);
    WindParser.clearCache();
    expect(identical(of('flex w-full'), first), isFalse);
  });

  test('self-wrapping counts under a prefix, a grow share does not', () {
    for (final String token in [
      'grow',
      'flex-grow',
      'flex-auto',
      'flex-1',
      'flex-12',
    ]) {
      expect(of('p-4 $token').selfWrapsInFlex, isTrue, reason: token);
      expect(of('p-4 $token').growsUnprefixed, isTrue, reason: token);
      expect(of('p-4 md:$token').selfWrapsInFlex, isTrue, reason: token);
      expect(of('p-4 md:$token').growsUnprefixed, isFalse, reason: token);
    }
    for (final String token in [
      'shrink',
      'flex-loose-5',
      'flex-shrink',
      'flex-initial',
    ]) {
      expect(of(token).selfWrapsInFlex, isTrue, reason: token);
      expect(of(token).growsUnprefixed, isFalse, reason: token);
    }
    for (final String token in [
      'grow-0',
      'shrink-0',
      'shrink-[5]',
      'flex-loose-x',
      'flex-none',
      'flex',
    ]) {
      expect(of(token).selfWrapsInFlex, isFalse, reason: token);
    }
  });

  test('a flex class that waits for an interaction alone is told apart', () {
    for (final String classes in [
      'hover:flex-1',
      'p-2 md:focus:grow',
      'active:shrink hover:flex-1',
    ]) {
      expect(of(classes).flexesOnlyInteracting, isTrue, reason: classes);
    }
    for (final String classes in [
      'p-2 hover:p-4',
      'flex-1 hover:p-4',
      'md:flex-1 hover:flex-1',
      'inactive:flex-1',
    ]) {
      expect(of(classes).flexesOnlyInteracting, isFalse, reason: classes);
    }
  });

  test('a justify-* that spreads the children is found without a prefix', () {
    expect(of('flex justify-evenly md:flex-col').spreadsUnprefixed, isTrue);
    expect(of('justify-start md:justify-evenly').spreadsUnprefixed, isFalse);
  });

  test('a justify-* that spreads the children is found under a prefix', () {
    for (final String classes in [
      'flex md:justify-between',
      'selected:justify-around',
      'md:dark:justify-evenly',
    ]) {
      expect(of(classes).spreadsUnderPrefix, isTrue, reason: classes);
    }
    for (final String classes in [
      'flex justify-between',
      'md:justify-center',
      'md:gap-2',
    ]) {
      expect(of(classes).spreadsUnderPrefix, isFalse, reason: classes);
    }
  });

  test('a mention is read off the text, whatever stands before it', () {
    final Map<String, bool Function(WindClassFacts)> mentions = {
      'hover:p-2': (facts) => facts.mentionsHover,
      'focus:p-2': (facts) => facts.mentionsFocus,
      'active:p-2': (facts) => facts.mentionsActive,
      'tv:p-2': (facts) => facts.mentionsTv,
      'large-text:p-2': (facts) => facts.mentionsLargeText,
      'self-center': (facts) => facts.mentionsSelf,
      'col-span-2': (facts) => facts.mentionsColSpan,
      'basis-1/2': (facts) => facts.mentionsBasis,
      'order-2': (facts) => facts.mentionsOrder,
      'selectable': (facts) => facts.mentionsSelectable,
      'p-[4%]': (facts) => facts.mentionsPercent,
      'mt-auto': (facts) => facts.mentionsAutoTopMargin,
      'h-10': (facts) => facts.mentionsHeight,
    };
    mentions.forEach((String token, bool Function(WindClassFacts) mentioned) {
      for (final String other in mentions.keys) {
        expect(mentioned(of('p-4 $other')), other == token, reason: other);
        expect(mentioned(of('md:$other')), other == token, reason: other);
      }
    });
  });

  test('withoutTv drops what stands behind a tv: prefix, and only that', () {
    expect(
      of('p-4 tv:p-8 tv:focus:ring-2 dark:tv:m-2 focus:p-1 tv-x').withoutTv,
      'p-4 focus:p-1 tv-x',
    );
  });

  test('withoutTruncate drops truncate under any prefix, and only that', () {
    expect(
      of('p-4 truncate md:truncate dark:hover:truncate text-truncate x')
          .withoutTruncate,
      'p-4 text-truncate x',
    );
  });

  test('no-shrink tokens count under a prefix', () {
    expect(of('shrink-0').neverShrinks, isTrue);
    expect(of('flex-loose-5').neverShrinks, isFalse);
    expect(of('hover:flex-none').neverShrinks, isTrue);
    expect(of('no-shrink-0').neverShrinks, isFalse);
  });

  test('only an unprefixed w-full is a bare full width', () {
    expect(of('flex\nw-full\n').hasBareFullWidth, isTrue);
    expect(of('md:w-full').hasBareFullWidth, isFalse);
    expect(of('max-w-full').hasBareFullWidth, isFalse);
  });

  test('only an unprefixed absolute is a bare one', () {
    expect(of('flex-1 absolute').hasBareAbsolute, isTrue);
    expect(of('flex-1 md:absolute').hasBareAbsolute, isFalse);
  });

  test('a width under any prefix sets the cross width', () {
    for (final String token in ['w-4', 'size-4', 'min-w-4', 'max-w-sm']) {
      expect(of(token).setsCrossWidth, isTrue, reason: token);
      expect(of('hover:$token').setsCrossWidth, isTrue, reason: token);
    }
    expect(of('h-4 min-h-4 border-w').setsCrossWidth, isFalse);
  });

  test('a share of the parent width counts under any prefix', () {
    for (final String token in ['w-full', 'size-1/2', 'w-[50%]']) {
      expect(of(token).hasWidthFraction, isTrue, reason: token);
      expect(of('md:$token').hasWidthFraction, isTrue, reason: token);
    }
    expect(
      of('w-4 w-[50px] max-w-full min-w-full h-full h-1/2').hasWidthFraction,
      isFalse,
    );
  });

  test('the last bare alignment wins and the prefixed ones are kept apart', () {
    final WindClassFacts facts = of(
      'text-left md:text-center text-right hover:text-end text-lg',
    );

    expect(facts.textAlign, TextAlign.right);
    expect(facts.prefixedTextAligns, {TextAlign.center, TextAlign.end});
    expect(of('text-lg').textAlign, isNull);
    expect(of('text-lg').prefixedTextAligns, isNull);
  });

  test('a flex share switches with its class and with the child itself', () {
    for (final String classes in const [
      'md:flex-1',
      'flex-1 md:flex-none',
      'flex-1 md:hidden',
      'hidden md:flex flex-1',
      'hidden lg:grid flex-1',
      'absolute md:relative flex-1',
    ]) {
      expect(of(classes).switchesFlex, isTrue, reason: classes);
    }
    for (final String classes in const [
      'flex-1',
      'flex-1 dark:bg-black',
      'block md:flex flex-1',
      'flex-1 md:relative',
    ]) {
      expect(of(classes).switchesFlex, isFalse, reason: classes);
    }
  });

  test('an items-* class behind a prefix', () {
    for (final String classes in const [
      'flex-col md:items-center',
      'items-center dark:md:items-stretch',
      'flex-col\nmd:items-start\n',
    ]) {
      expect(of(classes).alignsItemsUnderPrefix, isTrue, reason: classes);
    }
    for (final String classes in const [
      'items-center',
      'items-center md:flex-row',
      'md:place-items-center',
    ]) {
      expect(of(classes).alignsItemsUnderPrefix, isFalse, reason: classes);
    }
  });

  test('a flex share that starts or ends in the flow', () {
    for (final String classes in const [
      'md:flex-1',
      'flex-1 md:flex-none',
      'hidden lg:flex flex-1 md:grow-0',
    ]) {
      expect(of(classes).switchesFlexInFlow, isTrue, reason: classes);
    }
    for (final String classes in const [
      'flex-1',
      'flex-1 md:hidden',
      'hidden md:flex flex-1',
      'absolute md:relative flex-1',
    ]) {
      expect(of(classes).switchesFlexInFlow, isFalse, reason: classes);
    }
  });

  test('the classes that decide no wrapper', () {
    expect(
      of('hidden md:flex w-24 md:flex-1 basis-1/4 bg-white p-2').unshaped,
      'bg-white p-2',
    );
    expect(of('flex-1 w-full absolute').unshaped, isEmpty);
  });

  test('reads the percentages, the screen size and absolute', () {
    expect(of('md:p-[5%]').hasPercentPadding, isTrue);
    expect(of('p-[5px]').hasPercentPadding, isFalse);
    expect(of('left-[50%]').hasPercentInset, isTrue);
    expect(of('left-4').hasPercentInset, isFalse);
    expect(of('lg:h-screen').readsScreenSize, isTrue);
    expect(of('min-h-full').readsScreenSize, isTrue);
    expect(of('w-full h-full').readsScreenSize, isFalse);
    expect(of('md:absolute').isAbsolute, isTrue);
  });

  test('a size share is a fraction under any prefix', () {
    for (final String token in [
      'w-full',
      'w-1/2',
      'w-[50%]',
      'h-full',
      'h-1/3',
      'size-full',
    ]) {
      expect(of('p-4 $token').hasFraction, isTrue, reason: token);
      for (final String prefix in ['md', 'dark', 'ios']) {
        expect(of('$prefix:$token').hasFraction, isTrue, reason: prefix);
      }
    }
    for (final String token in [
      'w-32',
      'h-screen',
      'min-w-full',
      'max-w-[50%]',
      'basis-1/2',
    ]) {
      expect(of('md:$token').hasFraction, isFalse, reason: token);
    }
  });

  test('a limit is mentioned under any prefix', () {
    for (final String token in ['min-w-10', 'md:max-w-sm', 'dark:max-h-10']) {
      expect(of(token).mentionsLimit, isTrue, reason: token);
    }
    expect(of('w-1/2 max-lines-2').mentionsLimit, isFalse);
  });
}
