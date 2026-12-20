import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

/// Helper to wrap widget in MaterialApp with WindTheme
Widget wrapWithTheme(Widget child) {
  return MaterialApp(
    home: WindTheme(
      data: WindThemeData(),
      child: Scaffold(body: child),
    ),
  );
}

/// The fill of the first decorated box under the [WCheckbox], which is the
/// box the caller's `className` styles.
Color? boxColor(WidgetTester tester) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(WCheckbox),
      matching: find.byType(DecoratedBox),
    ),
  );

  for (final box in boxes) {
    final decoration = box.decoration;
    if (decoration is BoxDecoration && decoration.color != null) {
      return decoration.color;
    }
  }

  return null;
}

void main() {
  setUp(() {
    WindParser.clearCache();
  });

  group('WCheckbox States Enhancement', () {
    testWidgets('supports custom states prop', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WCheckbox(
            value: false,
            states: {'error'},
            className: 'w-5 h-5 border error:border-red-500',
          ),
        ),
      );

      expect(find.byType(WCheckbox), findsOneWidget);
    });

    testWidgets('merges custom states with built-in states', (tester) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WCheckbox(
            value: true, // adds 'checked' state
            disabled: true, // adds 'disabled' state
            states: {'error', 'loading'}, // custom states
            className: 'w-5 h-5',
          ),
        ),
      );

      expect(find.byType(WCheckbox), findsOneWidget);
    });

    testWidgets('works without custom states (backward compatibility)', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapWithTheme(
          WCheckbox(
            value: true,
            className: 'w-5 h-5 border checked:bg-blue-500',
          ),
        ),
      );

      expect(find.byType(WCheckbox), findsOneWidget);
    });
  });

  group('WFormCheckbox Widget Tests', () {
    group('Basic Rendering', () {
      testWidgets('renders checkbox in FormField', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              child: WFormCheckbox(
                value: false,
                className: 'w-5 h-5 border rounded',
              ),
            ),
          ),
        );

        expect(find.byType(WCheckbox), findsOneWidget);
      });

      testWidgets('renders with initial value', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(Form(child: WFormCheckbox(value: true))),
        );

        // Checked checkbox should show the check icon
        expect(find.byType(WFormCheckbox), findsOneWidget);
      });

      testWidgets('displays labelText', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Form(child: WFormCheckbox(labelText: 'I agree to terms')),
          ),
        );

        expect(find.text('I agree to terms'), findsOneWidget);
      });

      testWidgets('displays custom label widget', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Form(child: WFormCheckbox(label: const Text('Custom Label'))),
          ),
        );

        expect(find.text('Custom Label'), findsOneWidget);
      });

      testWidgets('displays hint', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Form(child: WFormCheckbox(hint: 'Optional but recommended')),
          ),
        );

        expect(find.text('Optional but recommended'), findsOneWidget);
      });
    });

    group('Form Validation', () {
      testWidgets('validator is called on Form.validate()', (tester) async {
        final formKey = GlobalKey<FormState>();
        bool validatorCalled = false;

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: false,
                labelText: 'Accept terms',
                validator: (value) {
                  validatorCalled = true;
                  return value != true ? 'Required' : null;
                },
              ),
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pump();

        expect(validatorCalled, isTrue);
      });

      testWidgets('shows error message when validation fails', (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: false,
                labelText: 'Accept terms',
                validator: (value) =>
                    value != true ? 'You must accept terms' : null,
              ),
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pump();

        expect(find.text('You must accept terms'), findsOneWidget);
      });

      testWidgets('hides error when showError is false', (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: false,
                showError: false,
                validator: (value) => value != true ? 'Required' : null,
              ),
            ),
          ),
        );

        formKey.currentState!.validate();
        await tester.pump();

        expect(find.text('Required'), findsNothing);
      });

      testWidgets('validation passes when checked', (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: true,
                validator: (value) => value != true ? 'Required' : null,
              ),
            ),
          ),
        );

        final isValid = formKey.currentState!.validate();
        await tester.pump();

        expect(isValid, isTrue);
      });
    });

    group('Hint and Error Priority', () {
      testWidgets('hint is hidden when error is shown', (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: false,
                hint: 'Please check to continue',
                validator: (value) => value != true ? 'Required' : null,
              ),
            ),
          ),
        );

        // Initially hint is visible
        expect(find.text('Please check to continue'), findsOneWidget);

        // Trigger validation
        formKey.currentState!.validate();
        await tester.pump();

        // Error visible, hint hidden
        expect(find.text('Required'), findsOneWidget);
        expect(find.text('Please check to continue'), findsNothing);
      });
    });

    group('Value Changes', () {
      testWidgets('toggling checkbox updates form state', (tester) async {
        final formKey = GlobalKey<FormState>();
        bool? currentValue = false;

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Form(
                  key: formKey,
                  child: WFormCheckbox(
                    value: currentValue!,
                    onChanged: (value) {
                      setState(() => currentValue = value);
                    },
                    labelText: 'Check me',
                    validator: (value) => value != true ? 'Required' : null,
                  ),
                );
              },
            ),
          ),
        );

        // Initially fails validation
        expect(formKey.currentState!.validate(), isFalse);

        // Tap checkbox
        await tester.tap(find.byType(WCheckbox));
        await tester.pumpAndSettle();

        // Now should pass
        expect(currentValue, isTrue);
        expect(formKey.currentState!.validate(), isTrue);
      });
    });

    group('Form Reset', () {
      testWidgets('Form.reset() restores to initial value', (tester) async {
        final formKey = GlobalKey<FormState>();
        bool currentValue = false;

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Form(
                  key: formKey,
                  child: WFormCheckbox(
                    value: currentValue,
                    onChanged: (value) {
                      setState(() => currentValue = value);
                    },
                  ),
                );
              },
            ),
          ),
        );

        // Toggle checkbox
        await tester.tap(find.byType(WCheckbox));
        await tester.pumpAndSettle();
        expect(currentValue, isTrue);

        // Reset form
        formKey.currentState!.reset();
        await tester.pump();

        // FormField value should be back to initial (false)
        expect(find.byType(WFormCheckbox), findsOneWidget);
      });

      testWidgets('Form.reset() clears error state', (tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: false,
                validator: (value) => value != true ? 'Required' : null,
              ),
            ),
          ),
        );

        // Trigger error
        formKey.currentState!.validate();
        await tester.pump();
        expect(find.text('Required'), findsOneWidget);

        // Reset
        formKey.currentState!.reset();
        await tester.pump();

        expect(find.text('Required'), findsNothing);
      });
    });

    group('onSaved Callback', () {
      testWidgets('onSaved is called when form is saved', (tester) async {
        final formKey = GlobalKey<FormState>();
        bool? savedValue;

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              key: formKey,
              child: WFormCheckbox(
                value: true,
                onSaved: (value) => savedValue = value,
              ),
            ),
          ),
        );

        formKey.currentState!.save();
        expect(savedValue, isTrue);
      });
    });

    group('Disabled State', () {
      testWidgets('disabled checkbox does not respond to taps', (tester) async {
        bool? changed;

        await tester.pumpWidget(
          wrapWithTheme(
            Form(
              child: WFormCheckbox(
                value: false,
                disabled: true,
                onChanged: (value) => changed = value,
              ),
            ),
          ),
        );

        await tester.tap(find.byType(WCheckbox));
        await tester.pump();

        expect(changed, isNull);
      });
    });

    group('Long Label', () {
      const longLabel =
          'I have read and agree to the Terms of Service and the Privacy '
          'Policy of this service.';

      Widget bounded(Widget child) {
        return wrapWithTheme(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 200, child: Form(child: child)),
          ),
        );
      }

      testWidgets('labelText wraps inside a bounded width', (tester) async {
        expect(longLabel.length, greaterThanOrEqualTo(70));

        await tester.pumpWidget(bounded(WFormCheckbox(labelText: longLabel)));

        expect(tester.takeException(), isNull);
        final labelRect = tester.getRect(find.text(longLabel));
        expect(labelRect.right, lessThanOrEqualTo(200));
        expect(labelRect.height, greaterThan(14 * 1.5));
      });

      testWidgets('a caller supplied Flexible label is not wrapped twice', (
        tester,
      ) async {
        await tester.pumpWidget(
          bounded(
            WFormCheckbox(
              label: Flexible(child: WText(longLabel, className: 'text-sm')),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.text(longLabel)).right,
          lessThanOrEqualTo(200),
        );
      });

      testWidgets(
        'a labelClassName with its own flex token is not wrapped twice',
        (tester) async {
          // `flex-1` makes WText wrap itself in Expanded, which was a working way
          // to get a wrapping label before labelText became flexible by default.
          await tester.pumpWidget(
            bounded(
              WFormCheckbox(
                labelText: longLabel,
                labelClassName: 'text-sm flex-1',
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(
            tester.getRect(find.text(longLabel)).right,
            lessThanOrEqualTo(200),
          );
        },
      );

      testWidgets('a labelClassName with shrink-0 keeps the label unshrunk', (
        tester,
      ) async {
        await tester.pumpWidget(
          bounded(
            WFormCheckbox(
              labelText: longLabel,
              labelClassName: 'text-sm shrink-0',
            ),
          ),
        );

        // The caller asked for no shrinking, so the label stays on one line
        // and overflows the 200 px box; the point is that the default
        // `flex-initial` does not override it and nothing asserts on parent
        // data.
        final error = tester.takeException();
        expect(error, isA<FlutterError>());
        expect(error.toString(), contains('overflowed'));
        expect(error.toString(), isNot(contains('ParentDataWidget')));
      });

      testWidgets('labelText lays out under unbounded width', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Form(child: WFormCheckbox(labelText: longLabel)),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(find.text(longLabel), findsOneWidget);
      });

      testWidgets('a short labelText keeps its natural width', (tester) async {
        await tester.pumpWidget(bounded(WFormCheckbox(labelText: 'Short')));

        expect(tester.takeException(), isNull);
        final rowRect = tester.getRect(find.byType(WAnchor).first);
        final labelRect = tester.getRect(find.text('Short'));
        expect(rowRect.right, labelRect.right);
        expect(rowRect.width, lessThan(200));
      });
    });

    group('External Value Updates', () {
      testWidgets('syncs when parent updates value from false to true', (
        tester,
      ) async {
        bool externalValue = false;

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    WFormCheckbox(value: externalValue, className: 'w-5 h-5'),
                    WButton(
                      onTap: () => setState(() => externalValue = true),
                      child: const Text('Set True'),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        expect(tester.widget<WCheckbox>(find.byType(WCheckbox)).value, isFalse);

        await tester.tap(find.text('Set True'));
        await tester.pump();

        expect(tester.widget<WCheckbox>(find.byType(WCheckbox)).value, isTrue);
      });

      testWidgets('syncs when parent updates value from true to false', (
        tester,
      ) async {
        bool externalValue = true;

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    WFormCheckbox(value: externalValue, className: 'w-5 h-5'),
                    WButton(
                      onTap: () => setState(() => externalValue = false),
                      child: const Text('Set False'),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        expect(tester.widget<WCheckbox>(find.byType(WCheckbox)).value, isTrue);

        await tester.tap(find.text('Set False'));
        await tester.pump();

        expect(tester.widget<WCheckbox>(find.byType(WCheckbox)).value, isFalse);
      });
    });

    group('Keyboard and Focus', () {
      // The labelled row used to wrap the box in a tappable `WAnchor` while
      // the box built its own tappable one, so Tab stopped twice: first on the
      // row, where nothing lit because the caller's `focus:` classes sit on
      // the box, then on the box itself.
      Future<({FocusNode before, FocusNode after, List<bool> changes})>
      pumpBetweenFields(
        WidgetTester tester, {
        String? labelText = 'Remember me',
        String? hint,
        bool disabled = false,
      }) async {
        final before = FocusNode(debugLabel: 'before');
        final after = FocusNode(debugLabel: 'after');
        addTearDown(before.dispose);
        addTearDown(after.dispose);
        final changes = <bool>[];
        bool value = false;

        await tester.pumpWidget(
          wrapWithTheme(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Focus(
                  focusNode: before,
                  child: const SizedBox(width: 40, height: 40),
                ),
                StatefulBuilder(
                  builder: (context, setState) {
                    return WFormCheckbox(
                      value: value,
                      onChanged: (next) {
                        changes.add(next);
                        setState(() => value = next);
                      },
                      labelText: labelText,
                      hint: hint,
                      disabled: disabled,
                      className: 'focus:bg-red-500',
                    );
                  },
                ),
                Focus(
                  focusNode: after,
                  child: const SizedBox(width: 40, height: 40),
                ),
              ],
            ),
          ),
        );

        before.requestFocus();
        await tester.pump();

        return (before: before, after: after, changes: changes);
      }

      Future<void> tab(WidgetTester tester) async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      testWidgets('a labelled checkbox is one Tab stop', (tester) async {
        final fields = await pumpBetweenFields(tester);

        await tab(tester);
        expect(fields.before.hasFocus, isFalse);
        expect(fields.after.hasFocus, isFalse);

        await tab(tester);
        expect(fields.after.hasPrimaryFocus, isTrue);
      });

      testWidgets('a hinted checkbox is one Tab stop', (tester) async {
        final fields = await pumpBetweenFields(
          tester,
          labelText: null,
          hint: 'Stay signed in on this device',
        );

        await tab(tester);
        await tab(tester);

        expect(fields.after.hasPrimaryFocus, isTrue);
      });

      testWidgets('the focused checkbox lights the focus classes on its box', (
        tester,
      ) async {
        await pumpBetweenFields(tester);
        expect(boxColor(tester), isNull);

        await tab(tester);

        expect(boxColor(tester), isNotNull);
      });

      testWidgets('Space toggles the focused checkbox once', (tester) async {
        final fields = await pumpBetweenFields(tester);

        await tab(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();

        expect(fields.changes, [true]);
      });

      testWidgets('a tap on the box toggles once', (tester) async {
        final fields = await pumpBetweenFields(tester);

        await tester.tap(find.byType(WCheckbox));
        await tester.pump();

        expect(fields.changes, [true]);
      });

      testWidgets('a tap on the label toggles once', (tester) async {
        final fields = await pumpBetweenFields(tester);

        await tester.tap(find.text('Remember me'));
        await tester.pump();

        expect(fields.changes, [true]);
      });

      testWidgets('reports one checked node named by the label', (
        tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        try {
          await pumpBetweenFields(tester);
          await tester.tap(find.text('Remember me'));
          await tester.pump();

          // The merged data is what reaches the platform: the label's node
          // absorbs the box's checked state and its tap action.
          final SemanticsData data = tester
              .getSemantics(find.text('Remember me'))
              .getSemanticsData();
          expect(data.flagsCollection.isChecked, CheckedState.isTrue);
          expect(data.label, 'Remember me');
          expect(data.hasAction(SemanticsAction.tap), isTrue);
        } finally {
          handle.dispose();
        }
      });

      testWidgets('a disabled checkbox is not a Tab stop and ignores input', (
        tester,
      ) async {
        final fields = await pumpBetweenFields(tester, disabled: true);

        await tab(tester);
        expect(fields.after.hasPrimaryFocus, isTrue);

        await tester.tap(find.text('Remember me'));
        await tester.tap(find.byType(WCheckbox));
        await tester.pump();
        expect(fields.changes, isEmpty);
      });

      testWidgets('the focused node spans the box and the label', (
        tester,
      ) async {
        await pumpBetweenFields(tester);

        await tab(tester);

        final Rect focused = FocusManager.instance.primaryFocus!.rect;
        final Rect box = tester.getRect(find.byType(WCheckbox));
        final Rect label = tester.getRect(find.text('Remember me'));
        expect(focused.left, lessThanOrEqualTo(box.left));
        expect(focused.right, greaterThanOrEqualTo(label.right));
      });

      testWidgets('Arrow Down from a field whose band misses the box lands on '
          'the checkbox', (tester) async {
        // The sign-in form a remote walks: a field indented past the box, then
        // the checkbox on the left and a link on the right of one row. Flutter
        // moves down to a candidate overlapping the field's horizontal band,
        // so a focus rect of the box alone lost to the link.
        final field = FocusNode(debugLabel: 'field');
        final link = FocusNode(debugLabel: 'link');
        addTearDown(field.dispose);
        addTearDown(link.dispose);

        await tester.pumpWidget(
          wrapWithTheme(
            SizedBox(
              width: 800,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 60),
                    child: Focus(
                      focusNode: field,
                      child: const SizedBox(width: 640, height: 40),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      WFormCheckbox(
                        onChanged: (_) {},
                        labelText: 'Remember me',
                      ),
                      Focus(
                        focusNode: link,
                        child: const SizedBox(width: 200, height: 20),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        field.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();

        expect(link.hasFocus, isFalse);
        expect(
          find.ancestor(
            of: find.byType(WCheckbox),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Focus &&
                  widget.focusNode == FocusManager.instance.primaryFocus,
            ),
          ),
          findsOneWidget,
        );
      });
    });
  });
}
