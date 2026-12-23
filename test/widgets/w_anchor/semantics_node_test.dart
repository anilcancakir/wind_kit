import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

void _nothing() {}

void main() {
  setUp(WindParser.clearCache);

  /// Pumps [child] into a semantics node that merges its content.
  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      home: WindTheme(
        data: WindThemeData(syncWithSystem: false),
        child: Scaffold(
          // A node that takes in what is below it, as a list item or a card.
          body: Semantics(
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [child],
            ),
          ),
        ),
      ),
    ),
  );

  /// What a screen reader stops at, in tree order: the label of each node the
  /// platform gets, then the states and the role it carries.
  List<String> read(WidgetTester tester) {
    final List<String> stops = <String>[];

    void visit(SemanticsNode node) {
      final SemanticsData data = node.getSemanticsData();
      final SemanticsFlags flags = data.flagsCollection;
      if (!node.isMergedIntoParent && data.label.isNotEmpty) {
        stops.add(
          <String>[
            data.label.replaceAll('\n', ', '),
            if (flags.isButton) 'button',
            if (flags.isEnabled == Tristate.isFalse) 'disabled',
            if (flags.isSelected == Tristate.isTrue) 'selected',
            if (flags.isToggled == Tristate.isTrue) 'on',
            if (flags.isToggled == Tristate.isFalse) 'off',
            if (flags.isChecked == CheckedState.isTrue) 'checked',
            if (flags.isExpanded == Tristate.isTrue) 'expanded',
            if (data.value.isNotEmpty) 'value ${data.value}',
            if (data.hint.isNotEmpty) 'hint ${data.hint}',
          ].join(' | '),
        );
      }
      node.visitChildren((SemanticsNode child) {
        visit(child);

        return true;
      });
    }

    visit(tester.getSemantics(find.byType(MaterialApp)));

    return stops;
  }

  Widget row(List<Widget> children) =>
      WDiv(className: 'flex flex-row gap-2', children: children);

  const Widget icon = WDiv(className: 'w-6 h-6');

  WAnchor clear({bool? selected, bool isDisabled = false}) => WAnchor(
    onTap: _nothing,
    semanticLabel: 'Clear',
    selected: selected,
    isDisabled: isDisabled,
    child: icon,
  );

  group('A labelled control beside a text', () {
    testWidgets('is a node of its own, as large as itself', (tester) async {
      await pump(tester, row([const WText('Today'), clear()]));

      expect(read(tester), ['Today', 'Clear | button']);
      expect(
        tester.getSemantics(find.byType(WAnchor)).rect.size,
        const Size(24, 24),
      );
    });

    testWidgets('and for a WButton, enabled, disabled and without a callback', (
      tester,
    ) async {
      for (final (WButton button, String said) in [
        (
          const WButton(onTap: _nothing, semanticLabel: 'Clear', child: icon),
          'Clear | button',
        ),
        (
          const WButton(
            onTap: _nothing,
            disabled: true,
            semanticLabel: 'Clear',
            child: icon,
          ),
          'Clear | button | disabled',
        ),
        (
          const WButton(semanticLabel: 'Clear', child: icon),
          'Clear | button | disabled',
        ),
      ]) {
        await pump(tester, row([const WText('Today'), button]));

        expect(read(tester), ['Today', said]);
      }
    });

    testWidgets('through a Focus around it, which states nothing', (
      tester,
    ) async {
      await pump(tester, row([const WText('Today'), Focus(child: clear())]));

      expect(read(tester), ['Today', 'Clear | button']);
    });

    testWidgets('keeps its action and its tooltip on that node', (
      tester,
    ) async {
      await pump(
        tester,
        row([
          const WText('Today'),
          WTooltip(message: 'Clears the day', child: clear()),
        ]),
      );

      final SemanticsData data = tester
          .getSemantics(find.byType(WAnchor))
          .getSemanticsData();
      expect(data.label, 'Clear');
      expect(data.tooltip, 'Clears the day');
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    });
  });

  group('A Semantics around a labelled control', () {
    testWidgets('folds into its node', (tester) async {
      for (final (Widget wrapped, String said) in [
        (Semantics(selected: true, child: clear()), 'selected'),
        (Semantics(toggled: true, child: clear()), 'on'),
        (Semantics(checked: true, child: clear()), 'checked'),
        (Semantics(expanded: true, child: clear()), 'expanded'),
        (Semantics(hint: 'later', child: clear()), 'hint later'),
        (Semantics(container: true, value: '4 s', child: clear()), 'value 4 s'),
        (
          Semantics(
            selected: true,
            child: const WButton(
              onTap: _nothing,
              semanticLabel: 'Clear',
              child: icon,
            ),
          ),
          'selected',
        ),
      ]) {
        await pump(tester, wrapped);

        expect(read(tester), ['Clear | button | $said']);
      }
    });

    testWidgets('folds from around the row the control stands in', (
      tester,
    ) async {
      await pump(
        tester,
        Semantics(selected: true, child: row([icon, clear()])),
      );

      expect(read(tester), ['Clear | button | selected']);
    });

    testWidgets('leaves two controls in one row their own nodes', (
      tester,
    ) async {
      await pump(
        tester,
        Semantics(
          selected: true,
          child: row([
            clear(),
            WAnchor(onTap: _nothing, semanticLabel: 'Star', child: icon),
          ]),
        ),
      );

      expect(read(tester), ['Clear | button', 'Star | button']);
      expect(
        [
          for (final Element anchor in find.byType(WAnchor).evaluate())
            tester
                .getSemantics(find.byWidget(anchor.widget))
                .getSemanticsData()
                .label,
        ],
        ['Clear', 'Star'],
      );
    });

    testWidgets('folds under a node or a list item that holds it alone', (
      tester,
    ) async {
      for (final Widget wrapped in [
        IndexedSemantics(index: 0, child: clear()),
        MergeSemantics(child: clear()),
        Semantics(container: true, child: clear()),
      ]) {
        await pump(tester, wrapped);

        final SemanticsNode node = tester.getSemantics(find.byType(WAnchor));
        expect(read(tester), ['Clear | button']);
        expect(node.childrenCount, 0, reason: '$wrapped');
        expect(node.isMergedIntoParent, isFalse, reason: '$wrapped');
      }
    });

    testWidgets('that moves with a key follows its new place', (tester) async {
      final GlobalKey key = GlobalKey();
      Widget control() => KeyedSubtree(key: key, child: clear());

      await pump(tester, Semantics(selected: true, child: control()));
      expect(read(tester), ['Clear | button | selected']);

      await pump(tester, row([const WText('Today'), control()]));
      expect(read(tester), ['Today', 'Clear | button']);
    });

    testWidgets('beside a text reads as before', (tester) async {
      await pump(
        tester,
        row([const WText('Today'), Semantics(selected: true, child: clear())]),
      );

      expect(read(tester), ['Today, Clear | button | selected']);
    });

    testWidgets('that starts to state something later still folds', (
      tester,
    ) async {
      await pump(tester, row([Semantics(child: clear())]));
      expect(read(tester), ['Clear | button']);

      await pump(tester, row([Semantics(selected: true, child: clear())]));
      expect(read(tester), ['Clear | button | selected']);
    });
  });

  group('The state of a control', () {
    testWidgets('is said by the control, beside a text too', (tester) async {
      await pump(tester, row([const WText('Today'), clear(selected: true)]));

      expect(read(tester), ['Today', 'Clear | button | selected']);
    });

    testWidgets('covers selected, toggled, checked and expanded', (
      tester,
    ) async {
      for (final String? label in ['Name', null]) {
        for (final (Widget control, String said) in [
          (
            WAnchor(
              onTap: _nothing,
              semanticLabel: label,
              selected: true,
              child: const Text('Name'),
            ),
            'Name | button | selected',
          ),
          (
            WAnchor(
              onTap: _nothing,
              semanticLabel: label,
              toggled: false,
              child: const Text('Name'),
            ),
            'Name | button | off',
          ),
          (
            WButton(
              onTap: _nothing,
              semanticLabel: label,
              checked: true,
              child: const Text('Name'),
            ),
            'Name | button | checked',
          ),
          (
            WButton(
              onTap: _nothing,
              semanticLabel: label,
              expanded: true,
              child: const Text('Name'),
            ),
            'Name | button | expanded',
          ),
          (
            WButton(
              semanticLabel: label,
              selected: true,
              toggled: true,
              child: const Text('Name'),
            ),
            'Name | button | disabled | selected | on',
          ),
        ]) {
          await pump(tester, control);

          expect(read(tester), [said]);
        }
      }
    });

    test('is a switch or a tick, not both', () {
      expect(
        () => WAnchor(toggled: true, checked: false, child: const Text('Name')),
        throwsAssertionError,
      );
      expect(
        () => WButton(toggled: true, checked: false, child: const Text('Name')),
        throwsAssertionError,
      );
    });

    testWidgets('makes a control of an anchor without a gesture', (
      tester,
    ) async {
      await pump(tester, const WAnchor(selected: true, child: WText('Here')));
      expect(read(tester), ['Here | button | selected']);

      await pump(tester, const WAnchor(child: WText('Here')));
      expect(read(tester), ['Here']);
    });
  });
}
