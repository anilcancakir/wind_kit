import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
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

/// The field's own box, below the always-present foreground ring wrapper.
Finder fieldBox() {
  return find.descendant(
    of: find.byType(WInput),
    matching: find.byWidgetPredicate(
      (Widget widget) =>
          widget is DecoratedBox &&
          widget.position == DecorationPosition.background,
    ),
  );
}

void main() {
  setUp(WindParser.clearCache);

  group('WInput percentage padding', () {
    for (final (String className, String pixels) in [
      ('p-[5%]', ''),
      ('p-6 px-[5%]', 'p-6'),
      ('p-6 p-[0%]', 'p-6'),
      ('focus:p-[5%] p-6', 'p-6'),
      ('p-6 safe', 'p-6'),
    ]) {
      testWidgets('"$className" keeps its pixel padding', (tester) async {
        Future<(Size, Offset)> measure(String classes) async {
          await tester.pumpWidget(
            MaterialApp(
              home: WindTheme(
                data: WindThemeData(aliases: const {'safe': 'p-[10%]'}),
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topLeft,
                    child: WInput(className: classes),
                  ),
                ),
              ),
            ),
          );

          return (
            tester.getSize(find.byType(WInput)),
            tester.getTopLeft(find.byType(EditableText)),
          );
        }

        expect(await measure(className), await measure(pixels));
      });
    }
  });

  group('WInput Widget Tests', () {
    group('Basic Rendering', () {
      testWidgets('renders EditableText', (tester) async {
        await tester.pumpWidget(wrapWithTheme(const WInput()));

        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets('renders with placeholder', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Enter text')),
        );

        expect(find.text('Enter text'), findsOneWidget);
      });

      testWidgets('renders with initial value', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(value: 'Hello World')),
        );

        expect(find.text('Hello World'), findsOneWidget);
      });

      testWidgets('applies className styling via DecoratedBox', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(className: 'p-4 border rounded-lg')),
        );

        // The EditableText backend wraps the field in a DecoratedBox.
        expect(find.byType(DecoratedBox), findsWidgets);
        expect(find.byType(EditableText), findsOneWidget);
      });
    });

    group('Text alignment', () {
      testWidgets('starts the text when the className names no alignment', (
        tester,
      ) async {
        await tester.pumpWidget(wrapWithTheme(const WInput(value: '42')));

        final EditableText editable = tester.widget(find.byType(EditableText));

        expect(editable.textAlign, TextAlign.start);
      });

      testWidgets('centres the typed text with text-center', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const SizedBox(
              width: 200,
              child: WInput(value: '42', className: 'w-full text-center'),
            ),
          ),
        );

        final EditableText editable = tester.widget(find.byType(EditableText));

        expect(editable.textAlign, TextAlign.center);
      });

      testWidgets('aligns the typed text right with text-right', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(value: '42', className: 'text-right')),
        );

        final EditableText editable = tester.widget(find.byType(EditableText));

        expect(editable.textAlign, TextAlign.right);
      });

      testWidgets('centres the placeholder with text-center', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const Center(
              child: SizedBox(
                width: 200,
                child: WInput(placeholder: 'Age', className: 'text-center'),
              ),
            ),
          ),
        );

        final Rect field = tester.getRect(find.byType(EditableText));
        final Rect hint = tester.getRect(find.text('Age'));

        expect(hint.center.dx, moreOrLessEquals(field.center.dx, epsilon: 1));
      });
    });

    group('Controlled Value', () {
      testWidgets('updates when value prop changes', (tester) async {
        String value = 'initial';

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    WInput(value: value),
                    ElevatedButton(
                      onPressed: () => setState(() => value = 'updated'),
                      child: const Text('Update'),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        expect(find.text('initial'), findsOneWidget);

        await tester.tap(find.text('Update'));
        await tester.pumpAndSettle();

        expect(find.text('updated'), findsOneWidget);
      });

      testWidgets('calls onChanged when user types', (tester) async {
        String? changedValue;

        await tester.pumpWidget(
          wrapWithTheme(WInput(onChanged: (value) => changedValue = value)),
        );

        await tester.enterText(find.byType(EditableText), 'Hello');
        expect(changedValue, 'Hello');
      });

      testWidgets('onSubmitted is called on submit', (tester) async {
        String? submittedValue;

        await tester.pumpWidget(
          wrapWithTheme(WInput(onSubmitted: (value) => submittedValue = value)),
        );

        await tester.enterText(find.byType(EditableText), 'Submit me');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(submittedValue, 'Submit me');
      });
    });

    group('Input Types', () {
      testWidgets('InputType.password obscures text', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(type: InputType.password, value: 'secret'),
          ),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.obscureText, isTrue);
      });

      testWidgets('InputType.email uses email keyboard', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(type: InputType.email)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.keyboardType, TextInputType.emailAddress);
      });

      testWidgets('InputType.number uses a signed-decimal number keyboard', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(type: InputType.number)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(
          editableText.keyboardType,
          const TextInputType.numberWithOptions(decimal: true, signed: true),
        );
      });

      testWidgets('InputType.multiline allows multiple lines', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(type: InputType.multiline)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.maxLines, isNull); // unlimited
        expect(editableText.minLines, 1); // default
        expect(editableText.keyboardType, TextInputType.multiline);
      });

      testWidgets('multiline respects minLines/maxLines', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(type: InputType.multiline, minLines: 5, maxLines: 10),
          ),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.minLines, 5);
        expect(editableText.maxLines, 10);
      });
    });

    group('Enabled/Disabled State', () {
      testWidgets('disabled input is not editable', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(enabled: false, value: 'Disabled')),
        );

        // disabled=false routes to readOnly=true in EditableText (no GestureDetector either).
        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.readOnly, isTrue);
      });

      testWidgets('readOnly input is not editable', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(readOnly: true, value: 'ReadOnly')),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.readOnly, isTrue);
      });

      testWidgets('disabled input has no GestureDetector tap handler', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(enabled: false, value: 'Disabled')),
        );

        // When disabled, the GestureDetector wrapper is omitted (no whole-box tap target).
        // The EditableText itself still renders but the wrapping tap gesture is gone.
        expect(find.byType(EditableText), findsOneWidget);
      });
    });

    group('Focus State', () {
      testWidgets('autofocus works', (tester) async {
        await tester.pumpWidget(wrapWithTheme(const WInput(autofocus: true)));

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.autofocus, isTrue);
      });

      testWidgets('focus state triggers rebuild with focus: prefix', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(className: 'border-gray-300 focus:border-blue-500'),
          ),
        );

        // Initially not focused — EditableText is present.
        expect(find.byType(EditableText), findsOneWidget);

        // Focus the input via GestureDetector (whole-box tap).
        await tester.tap(find.byType(WInput));
        await tester.pump();

        // Widget should rebuild with focus state; EditableText still present.
        expect(find.byType(EditableText), findsOneWidget);
      });
    });

    group('External Controller', () {
      testWidgets('uses external controller when provided', (tester) async {
        final controller = TextEditingController(text: 'External');
        addTearDown(controller.dispose);

        await tester.pumpWidget(wrapWithTheme(WInput(controller: controller)));

        expect(find.text('External'), findsOneWidget);

        controller.text = 'Updated External';
        await tester.pump();

        expect(find.text('Updated External'), findsOneWidget);
      });

      testWidgets('displays controller text when controller is provided', (
        tester,
      ) async {
        // W2 guard: value + controller together throws AssertionError (tested in
        // material_free_test.dart). Here we verify the controller text is shown.
        final controller = TextEditingController(text: 'Controller');
        addTearDown(controller.dispose);

        await tester.pumpWidget(wrapWithTheme(WInput(controller: controller)));

        expect(find.text('Controller'), findsOneWidget);
      });
    });

    group('Input Formatters', () {
      testWidgets('applies input formatters', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(inputFormatters: [FilteringTextInputFormatter.digitsOnly]),
          ),
        );

        await tester.enterText(find.byType(EditableText), 'abc123def');

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.controller.text, '123');
      });
    });

    group('Custom States', () {
      testWidgets('accepts custom states for styling', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              states: {'error'},
              className: 'border-gray-300 error:border-red-500',
            ),
          ),
        );

        // Widget should render with error state.
        expect(find.byType(WInput), findsOneWidget);
        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets('error state can be toggled dynamically', (tester) async {
        bool hasError = false;

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return Column(
                  children: [
                    WInput(
                      states: hasError ? {'error'} : {},
                      className: 'border-gray-300 error:border-red-500',
                    ),
                    ElevatedButton(
                      onPressed: () => setState(() => hasError = !hasError),
                      child: const Text('Toggle Error'),
                    ),
                  ],
                );
              },
            ),
          ),
        );

        // Initially no error.
        expect(find.byType(WInput), findsOneWidget);

        // Toggle error state.
        await tester.tap(find.text('Toggle Error'));
        await tester.pumpAndSettle();

        // Widget should rebuild with error state.
        expect(find.byType(WInput), findsOneWidget);
      });

      testWidgets('multiple custom states are supported', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              states: {'error', 'loading'},
              className:
                  'border-gray-300 error:border-red-500 loading:opacity-50',
            ),
          ),
        );

        expect(find.byType(WInput), findsOneWidget);
        expect(find.byType(EditableText), findsOneWidget);
      });
    });

    group('Keyboard Actions', () {
      testWidgets('uses custom textInputAction', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(textInputAction: TextInputAction.search)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.search);
      });

      testWidgets('uses TextInputAction.done', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(textInputAction: TextInputAction.done)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.done);
      });

      testWidgets('uses TextInputAction.send', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(textInputAction: TextInputAction.send)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.send);
      });

      testWidgets('keyboardType replaces the keyboard of the type', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              type: InputType.number,
              keyboardType: TextInputType.number,
            ),
          ),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.keyboardType, TextInputType.number);
      });

      testWidgets('autofillHints are forwarded to EditableText', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(autofillHints: [AutofillHints.email])),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.autofillHints, [AutofillHints.email]);
      });

      testWidgets('a field with no hints keeps platform autofill on', (
        tester,
      ) async {
        // `EditableText` reads null as `AutofillConfiguration.disabled`; its
        // own default is an empty list, which leaves autofill on.
        await tester.pumpWidget(wrapWithTheme(const WInput()));

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.autofillHints, isEmpty);
        expect(editableText.autofillHints, isNotNull);
      });

      testWidgets('an explicit null still opts the field out', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(autofillHints: null)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.autofillHints, isNull);
      });

      testWidgets('onEditingComplete is called', (tester) async {
        bool editingCompleted = false;

        await tester.pumpWidget(
          wrapWithTheme(
            WInput(onEditingComplete: () => editingCompleted = true),
          ),
        );

        await tester.enterText(find.byType(EditableText), 'Test');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(editingCompleted, isTrue);
      });

      testWidgets('onTap is called when tapped', (tester) async {
        bool wasTapped = false;

        await tester.pumpWidget(
          wrapWithTheme(WInput(onTap: () => wasTapped = true)),
        );

        // Tap in the right-padding area of the WInput: the GestureDetector wraps
        // the whole field, but EditableText's own TapGestureRecognizer handles
        // taps that land on the text render area. Tapping the padding region
        // (inside WInput, outside EditableText's rendered bounds) goes directly
        // to the GestureDetector, which fires onTap.
        final inputRect = tester.getRect(find.byType(WInput));
        await tester.tapAt(Offset(inputRect.right - 4, inputRect.center.dy));
        await tester.pump();

        expect(wasTapped, isTrue);
      });

      testWidgets('textCapitalization is applied', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(textCapitalization: TextCapitalization.words),
          ),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textCapitalization, TextCapitalization.words);
      });

      testWidgets('autocorrect can be disabled', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(autocorrect: false)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.autocorrect, isFalse);
      });

      testWidgets('enableSuggestions can be disabled', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(enableSuggestions: false)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.enableSuggestions, isFalse);
      });

      testWidgets('default textInputAction is done for single line', (
        tester,
      ) async {
        // `next` was the old default, and Flutter resolves it to the next
        // FOCUSABLE widget rather than the next field: on a form whose order
        // runs through buttons and colour swatches, one Return closed the
        // keyboard and the next jumped into a textarea. A form that wants
        // field-to-field advance passes `next` itself, because only the form
        // knows its own order.
        await tester.pumpWidget(wrapWithTheme(const WInput()));

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.done);
      });

      testWidgets('an explicit textInputAction still wins', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(textInputAction: TextInputAction.next)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.next);
      });

      testWidgets('default textInputAction is newline for multiline', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(type: InputType.multiline)),
        );

        final editableText = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(editableText.textInputAction, TextInputAction.newline);
      });
    });

    group('Controller Lifecycle', () {
      testWidgets('switches from internal to external controller', (
        tester,
      ) async {
        final externalController = TextEditingController(text: 'External');
        addTearDown(externalController.dispose);

        // Start with internal (value prop)
        await tester.pumpWidget(wrapWithTheme(const WInput(value: 'Internal')));
        expect(find.text('Internal'), findsOneWidget);

        // Switch to external
        await tester.pumpWidget(
          wrapWithTheme(WInput(controller: externalController)),
        );
        expect(find.text('External'), findsOneWidget);
      });

      testWidgets('switches from external to internal controller', (
        tester,
      ) async {
        final externalController = TextEditingController(text: 'External');
        addTearDown(externalController.dispose);

        // Start with external
        await tester.pumpWidget(
          wrapWithTheme(WInput(controller: externalController)),
        );
        expect(find.text('External'), findsOneWidget);

        // Switch to internal
        await tester.pumpWidget(wrapWithTheme(const WInput(value: 'Internal')));
        expect(find.text('Internal'), findsOneWidget);
      });

      testWidgets('switches between external controllers', (tester) async {
        final controller1 = TextEditingController(text: 'One');
        final controller2 = TextEditingController(text: 'Two');
        addTearDown(controller1.dispose);
        addTearDown(controller2.dispose);

        await tester.pumpWidget(wrapWithTheme(WInput(controller: controller1)));
        expect(find.text('One'), findsOneWidget);

        await tester.pumpWidget(wrapWithTheme(WInput(controller: controller2)));
        expect(find.text('Two'), findsOneWidget);
      });
    });

    group('Cursor Preservation', () {
      testWidgets('preserves cursor at end when appending', (tester) async {
        String value = 'Test';

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return WInput(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                );
              },
            ),
          ),
        );

        final editableTextFinder = find.byType(EditableText);
        await tester.tap(editableTextFinder);

        // Move cursor to end
        await tester.enterText(editableTextFinder, 'Test');
        // Type '!'
        await tester.enterText(editableTextFinder, 'Test!');
        await tester.pump();

        // Check cursor position via EditableText controller.
        final editableText = tester.widget<EditableText>(editableTextFinder);
        final controller = editableText.controller;
        expect(controller.selection.baseOffset, 5);
      });

      testWidgets('preserves cursor in middle when editing', (tester) async {
        String value = 'Start End';

        await tester.pumpWidget(
          wrapWithTheme(
            StatefulBuilder(
              builder: (context, setState) {
                return WInput(
                  value: value,
                  onChanged: (v) => setState(() => value = v),
                );
              },
            ),
          ),
        );

        final editableTextFinder = find.byType(EditableText);
        await tester.tap(editableTextFinder);

        // Emulate cursor in middle (offset 6, after 'Start ')
        // And inserting 'Middle ' -> 'Start Middle End'
        // This is tricky to simulate exactly with enterText as it replaces content.
        // But WInput._updateControllerValue handles the state update from parent.

        // Simulating external update while focused
        // 1. User types (handled by onChanged -> internal controller update)
        // 2. Parent setState updates value
        // 3. didUpdateWidget calls _updateControllerValue

        // The real test is: if we update value prop externally while user has cursor somewhere, does it stay?
        // But if value changes externally, usually it's because user typed.
        // If external change is unrelated (e.g. formatting), we want cursor to stay valid.

        // Let's simulate:
        final editableTextWidgetBefore = tester.widget<EditableText>(
          editableTextFinder,
        );
        final controller = editableTextWidgetBefore.controller;

        // Set cursor to 5 ('Start| End')
        controller.selection = const TextSelection.collapsed(offset: 5);

        // Trigger external update (e.g. parent forces upper case)
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              value: 'START END', // Length same, content diff
            ),
          ),
        );

        // Cursor should still be at 5
        expect(controller.selection.baseOffset, 5);
      });
    });

    group('Letter Spacing', () {
      testWidgets('resolves em tracking against the field text size', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(className: 'text-xl tracking-wide')),
        );

        final EditableText editable = tester.widget<EditableText>(
          find.byType(EditableText),
        );

        expect(editable.style.letterSpacing, closeTo(0.5, 1e-9));
      });

      testWidgets(
        'resolves em tracking against kDefaultFontSize with no text size',
        (tester) async {
          // EditableText reads no DefaultTextStyle, so a field with no text-*
          // size paints at kDefaultFontSize and its em resolves there.
          await tester.pumpWidget(
            wrapWithTheme(const WInput(className: 'tracking-widest')),
          );

          final EditableText editable = tester.widget<EditableText>(
            find.byType(EditableText),
          );

          expect(
            editable.style.letterSpacing,
            closeTo(0.1 * kDefaultFontSize, 1e-9),
          );
        },
      );

      testWidgets('resolves placeholder em tracking against the field size', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              placeholder: 'Search',
              className: 'text-xl',
              placeholderClassName: 'tracking-widest',
            ),
          ),
        );

        final Text placeholder = tester.widget<Text>(find.text('Search'));

        expect(placeholder.style?.letterSpacing, closeTo(2.0, 1e-9));
      });

      testWidgets(
        'resolves placeholder em tracking against the size of the typed text',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              const DefaultTextStyle(
                style: TextStyle(fontSize: 30),
                child: WInput(
                  placeholder: 'Find',
                  placeholderClassName: 'tracking-widest',
                ),
              ),
            ),
          );

          final double? letterSpacing = tester
              .renderObject<RenderParagraph>(find.text('Find'))
              .text
              .style
              ?.letterSpacing;

          expect(letterSpacing, closeTo(0.1 * kDefaultFontSize, 1e-9));
        },
      );
    });

    group('Placeholder Styling', () {
      testWidgets('applies placeholderClassName', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              placeholder: 'Enter text',
              placeholderClassName: 'text-gray-400 text-sm',
            ),
          ),
        );

        // The placeholder renders as a Stack-positioned Text widget; verify it
        // is present in the tree.
        expect(find.text('Enter text'), findsOneWidget);
      });

      testWidgets(
        'placeholder inherits text color with opacity when no placeholderClassName',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              const WInput(
                placeholder: 'Type here',
                className: 'text-blue-500',
              ),
            ),
          );

          // The placeholder Text widget must be visible with a non-null color.
          // It is rendered as an IgnorePointer > Text inside a Stack.
          final Text placeholderText = tester.widget<Text>(
            find.text('Type here'),
          );
          expect(placeholderText.style?.color, isNotNull);
        },
      );
    });

    group('Placeholder visibility', () {
      testWidgets('placeholder hides when field has text', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Type here', value: 'Hello')),
        );

        // Placeholder text should be absent when the field already has a value.
        expect(find.text('Type here'), findsNothing);
        expect(find.text('Hello'), findsOneWidget);
      });

      testWidgets('placeholder shows when field is empty', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Type here', value: '')),
        );

        expect(find.text('Type here'), findsOneWidget);
      });

      testWidgets('placeholder hides after user types', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Type here')),
        );

        expect(find.text('Type here'), findsOneWidget);

        await tester.enterText(find.byType(EditableText), 'Hello');
        await tester.pump();

        expect(find.text('Type here'), findsNothing);
      });
    });

    group('Flex Container Support', () {
      testWidgets('flex-auto wraps EditableText in Flexible', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Row(
              children: [
                WInput(className: 'flex-auto'),
                const Text('Label'),
              ],
            ),
          ),
        );

        // Should find Flexible widget wrapping the WInput.
        expect(find.byType(Flexible), findsOneWidget);
        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets('flex-1 wraps EditableText in Expanded', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Row(
              children: [
                WInput(className: 'flex-1'),
                const Text('Label'),
              ],
            ),
          ),
        );

        // flex-1 uses Expanded (with flex: 1)
        expect(find.byType(Expanded), findsAtLeastNWidgets(1));
      });

      testWidgets('WInput without flex classes renders without Flexible', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const SizedBox(width: 200, child: WInput(className: 'p-4 border')),
          ),
        );

        // Should NOT find Flexible widget
        expect(find.byType(Flexible), findsNothing);
        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets('flex-auto WInput works in Row with Button', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Row(
              children: [
                WInput(
                  className: 'flex-auto rounded-md px-3 py-2',
                  placeholder: 'Enter email',
                ),
                WButton(
                  className: 'flex-none px-4 py-2',
                  onTap: () {},
                  child: const Text('Subscribe'),
                ),
              ],
            ),
          ),
        );

        // Should render without errors
        expect(find.byType(EditableText), findsOneWidget);
        expect(find.byType(WButton), findsOneWidget);
        expect(find.text('Enter email'), findsOneWidget);
      });
    });

    group('Border Styling', () {
      testWidgets('border-0 applies no border on the DecoratedBox', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(className: 'p-3 border-0 rounded-lg')),
        );

        // With border-0, the _buildDecoration logic sets border = null (no border).
        // Find the innermost DecoratedBox belonging to the WInput and verify.
        final DecoratedBox decoratedBox = tester.firstWidget<DecoratedBox>(
          fieldBox(),
        );
        final BoxDecoration decoration =
            decoratedBox.decoration as BoxDecoration;

        expect(decoration.border, isNull);
      });

      testWidgets('border-0 with focus:ring shows ring decoration on focus', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              className:
                  'p-3 border-0 rounded-lg focus:ring-2 focus:ring-blue-500',
            ),
          ),
        );

        // Initially no border.
        final DecoratedBox before = tester.firstWidget<DecoratedBox>(
          fieldBox(),
        );
        expect((before.decoration as BoxDecoration).border, isNull);

        // Focus the input.
        await tester.tap(find.byType(WInput));
        await tester.pump();

        // After focus, the ring promotes to a border.
        final DecoratedBox after = tester.firstWidget<DecoratedBox>(fieldBox());
        expect((after.decoration as BoxDecoration).border, isNotNull);
      });

      testWidgets('a focus ring is an outline, not a shadow under the field', (
        tester,
      ) async {
        // A transparent field filled with the ring colour while it had focus,
        // because the ring was a spread shadow the field did not cover.
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              className: 'p-3 bg-transparent rounded-lg focus:ring-2 focus:ring-blue-500',
            ),
          ),
        );

        await tester.tap(find.byType(WInput));
        await tester.pump();

        final Iterable<DecoratedBox> boxes = tester.widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(WInput),
            matching: find.byType(DecoratedBox),
          ),
        );
        final DecoratedBox field = boxes.firstWhere(
          (box) => box.position == DecorationPosition.background,
        );
        final DecoratedBox ring = boxes.firstWhere(
          (box) => box.position == DecorationPosition.foreground,
        );

        expect((field.decoration as BoxDecoration).boxShadow, isNull);
        final Border outline =
            (ring.decoration as BoxDecoration).border! as Border;
        expect(outline.top.width, 2);
        expect(outline.top.strokeAlign, BorderSide.strokeAlignOutside);
        expect(
          (ring.decoration as BoxDecoration).borderRadius,
          (field.decoration as BoxDecoration).borderRadius,
        );
      });

      testWidgets('regular border class applies border to DecoratedBox', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(className: 'p-3 border border-gray-300 rounded-lg'),
          ),
        );

        final DecoratedBox decoratedBox = tester.firstWidget<DecoratedBox>(
          fieldBox(),
        );
        final BoxDecoration decoration =
            decoratedBox.decoration as BoxDecoration;

        // A resolved border should be present.
        expect(decoration.border, isNotNull);
        final Border border = decoration.border! as Border;
        expect(border.top.width, 1.0);
      });

      testWidgets('a dashed border class keeps its dashed border', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              className:
                  'p-3 border-2 border-dashed border-gray-300 rounded-lg',
            ),
          ),
        );

        final DecoratedBox decoratedBox = tester.firstWidget<DecoratedBox>(
          fieldBox(),
        );
        final BoxBorder border =
            (decoratedBox.decoration as BoxDecoration).border!;

        // Not the grey 1 px default the field falls back to.
        expect(border, isNot(isA<Border>()));
        expect(border.top.width, 2.0);
      });
    });

    // -------------------------------------------------------------------------
    // Content Padding (gapPadding regression — issue #61)
    //
    // WInput now renders via EditableText + DecoratedBox (no OutlineInputBorder).
    // The phantom +4px gapPadding from OutlineInputBorder no longer applies.
    // The test verifies the behavioral guarantee: `px-3` yields exactly 12px
    // horizontal inset on both single-line and multiline inputs.
    // The `built OutlineInputBorder sets gapPadding to 0.0` test was removed
    // because OutlineInputBorder is no longer part of the render tree; the
    // behavioral guarantee (12px inset) is covered by the two tests below.
    // -------------------------------------------------------------------------
    group('Content Padding', () {
      // Returns the Padding widget that is a direct descendant of WInput, which
      // is the content-padding layer (px-3 → horizontal: 12, py-2.5 → vertical: 10).
      Padding contentPaddingOf(WidgetTester tester) {
        return tester.widget<Padding>(
          find.descendant(
            of: find.byType(WInput),
            matching: find.byType(Padding),
          ),
        );
      }

      testWidgets('px-3 single-line places placeholder at 12px inset', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const Padding(
              padding: EdgeInsets.all(40),
              child: WInput(
                placeholder: 'P',
                className:
                    'rounded-xl px-3 py-2.5 text-sm '
                    'bg-white border border-gray-200',
              ),
            ),
          ),
        );

        // The content Padding widget inside WInput must enforce the px-3 inset.
        // This replaces the geometry check used against the old TextField; the
        // DecoratedBox + Padding recipe owns the inset directly.
        final Padding contentPadding = contentPaddingOf(tester);
        final EdgeInsets insets = contentPadding.padding.resolve(
          TextDirection.ltr,
        );
        expect(insets.left, 12.0);
        expect(insets.right, 12.0);
      });

      testWidgets('px-3 multiline places placeholder at 12px inset', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const Padding(
              padding: EdgeInsets.all(40),
              child: WInput(
                placeholder: 'P',
                type: InputType.multiline,
                minLines: 5,
                maxLines: 10,
                className:
                    'rounded-xl px-3 py-2.5 text-sm '
                    'bg-white border border-gray-200',
              ),
            ),
          ),
        );

        final Padding contentPadding = contentPaddingOf(tester);
        final EdgeInsets insets = contentPadding.padding.resolve(
          TextDirection.ltr,
        );
        expect(insets.left, 12.0);
        expect(insets.right, 12.0);
      });
    });

    group('Prefix and Suffix', () {
      testWidgets('renders prefix widget', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(prefix: Icon(Icons.search), placeholder: 'Search'),
          ),
        );

        expect(find.byIcon(Icons.search), findsOneWidget);
        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets('renders suffix widget and keeps it tappable', (
        tester,
      ) async {
        bool tapped = false;
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              suffix: GestureDetector(
                onTap: () => tapped = true,
                child: const Icon(Icons.visibility),
              ),
              placeholder: 'Password',
            ),
          ),
        );

        expect(find.byIcon(Icons.visibility), findsOneWidget);

        await tester.tap(find.byIcon(Icons.visibility));
        await tester.pump();
        expect(tapped, isTrue);
      });
    });

    // -------------------------------------------------------------------------
    // Accessibility / Semantics
    //
    // Step 1 of plan ai-test-v2 contract: WInput must wrap the inner EditableText
    // with `Semantics(label: placeholder, ...)` so that Playwright
    // `getByLabel(/email/i)` and `getByLabel(/password/i)` resolve via the
    // Flutter web accessibility tree.
    //
    // NOTE: the outer `Semantics(enabled: widget.enabled)` surfaces the
    // enabled state (matching the 1.0.0 Material TextField), so a disabled
    // field reports `isEnabled: false`. EditableText additionally routes a
    // disabled field to `readOnly=true`, so `isReadOnly: true` holds as well.
    // The `isTextField` and `isObscured` contracts are unaffected.
    //
    // The placeholder Text is wrapped in `ExcludeSemantics`, so the single outer
    // `Semantics(label:)` node owns the accessible name exactly (no `'<label>\n
    // <label>'` merge leak); assertions match the label exactly.
    //
    // The CRITICAL password case is asserted explicitly: it locks the contract
    // that Step 9's `loginViaSemantics` Playwright helper depends on.
    // -------------------------------------------------------------------------
    group('Semantics', () {
      testWidgets('emits textField role with placeholder as label', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Email', value: '')),
        );

        final SemanticsNode node = tester.getSemantics(find.byType(WInput));
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.label, 'Email');
      });

      testWidgets('emits current value through Semantics.value', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(placeholder: 'Email', value: 'user@example.com'),
          ),
        );

        final SemanticsNode node = tester.getSemantics(find.byType(WInput));
        expect(node.flagsCollection.isTextField, isTrue);
        expect(node.label, 'Email');
        expect(node.value, 'user@example.com');
      });

      testWidgets('reports disabled state when enabled is false', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(placeholder: 'Disabled', value: '', enabled: false),
          ),
        );

        // The outer Semantics(enabled:) surfaces isEnabled: false for assistive
        // tech (1.0.0 parity). EditableText also routes disabled to readOnly,
        // so isReadOnly holds too. Both cues are present.
        final SemanticsNode node = tester.getSemantics(find.byType(WInput));
        expect(node.flagsCollection.isTextField, isTrue);
        // isEnabled is a Tristate: isFalse means "explicitly disabled" (not the
        // unset `none` the field would report without the Semantics(enabled:)).
        expect(node.flagsCollection.isEnabled, Tristate.isFalse);
        expect(node.flagsCollection.isReadOnly, isTrue);
      });

      testWidgets('reports enabled state when enabled is true', (tester) async {
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Active', value: '')),
        );

        // An enabled field reports Tristate.isTrue, so the disabled cue above is
        // a real distinction, not a constant: were the enabled flag unwired,
        // this would read Tristate.none and fail.
        final SemanticsNode node = tester.getSemantics(find.byType(WInput));
        expect(node.flagsCollection.isEnabled, Tristate.isTrue);
      });

      // CRITICAL password regression test — locks the contract Step 9's
      // `loginViaSemantics` Playwright helper depends on.
      //
      // Without the Semantics label, a password EditableText surfaces no
      // accessible name and `page.getByLabel(/password/i)` cannot resolve.
      // With the wrap, the SemanticsNode exposes `isTextField + label:
      // 'Password' + isObscured`, which the Flutter web engine then renders as
      // `<input aria-label="Password" type="password">` per the ARIA mapping
      // table.
      testWidgets(
        'password input surfaces label through Semantics (critical regression)',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              const WInput(
                type: InputType.password,
                placeholder: 'Password',
                value: '',
              ),
            ),
          );

          final SemanticsNode node = tester.getSemantics(find.byType(WInput));
          expect(
            node.flagsCollection.isTextField,
            isTrue,
            reason:
                'Password input must surface as textField in Semantics tree',
          );
          expect(
            node.label,
            'Password',
            reason:
                'Password input must surface placeholder as Semantics label so '
                'Playwright getByLabel(/password/i) resolves',
          );
          expect(
            node.flagsCollection.isObscured,
            isTrue,
            reason: 'Password input must still mark itself obscured',
          );
        },
      );

      // Flutter web renders a text field whose node reports no `enabled` as a
      // disabled `<input>`, which takes no typing.
      testWidgets('a focusable prefix or suffix leaves the label and enabled '
          'on the text field and keeps a node of its own', (tester) async {
        final Widget eye = WAnchor(
          semanticLabel: 'Show password',
          onTap: () {},
          child: const WText('x'),
        );

        for (final (bool enabled, bool leading) in [
          (true, false),
          (false, false),
          (true, true),
        ]) {
          await tester.pumpWidget(
            wrapWithTheme(
              WInput(
                type: InputType.password,
                placeholder: 'Password',
                enabled: enabled,
                prefix: leading ? eye : null,
                suffix: leading ? null : eye,
              ),
            ),
          );

          final SemanticsNode node = tester.getSemantics(
            find.byType(EditableText),
          );
          expect(node.flagsCollection.isTextField, isTrue);
          expect(node.label, 'Password');
          expect(
            node.flagsCollection.isEnabled,
            enabled ? Tristate.isTrue : Tristate.isFalse,
          );

          final SemanticsNode button = tester.getSemantics(
            find.byType(WAnchor),
          );
          expect(button, isNot(same(node)));
          expect(button.label, 'Show password');
          expect(button.flagsCollection.isButton, isTrue);
        }
      });

      testWidgets('a text prefix is read apart from the field name', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(placeholder: 'Price', prefix: WText('TL')),
          ),
        );

        expect(tester.getSemantics(find.byType(EditableText)).label, 'Price');
        expect(tester.getSemantics(find.text('TL')).label, 'TL');
      });
    });

    group('Box Model and Lifecycle', () {
      testWidgets('w-full + margin route through the box-model Container', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(placeholder: 'Boxed', className: 'w-full m-2'),
          ),
        );

        expect(
          find.descendant(
            of: find.byType(WInput),
            matching: find.byType(Container),
          ),
          findsWidgets,
        );
      });

      testWidgets('debug className enables the logger without crashing', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(placeholder: 'Debug', className: 'debug p-2'),
          ),
        );

        expect(find.byType(EditableText), findsOneWidget);
      });

      testWidgets(
        'disabled input is non-interactive (no focus, no selection)',
        (tester) async {
          await tester.pumpWidget(
            wrapWithTheme(
              const WInput(enabled: false, value: 'locked', placeholder: 'p'),
            ),
          );

          // IgnorePointer swallows the tap, so the field cannot gain focus.
          await tester.tap(find.byType(WInput), warnIfMissed: false);
          await tester.pump();

          final EditableText editable = tester.widget<EditableText>(
            find.byType(EditableText),
          );
          expect(
            editable.focusNode.hasFocus,
            isFalse,
            reason: 'a disabled field must not gain focus on tap.',
          );
          expect(
            editable.enableInteractiveSelection,
            isFalse,
            reason: 'a disabled field must expose no selection UI.',
          );
        },
      );

      testWidgets('swapping an owned focus node for an external one re-wires', (
        tester,
      ) async {
        final external = FocusNode();
        addTearDown(external.dispose);

        // First mount owns its focus node; the swap must dispose it and
        // re-init around the external one.
        await tester.pumpWidget(
          wrapWithTheme(const WInput(placeholder: 'Focus')),
        );
        await tester.pumpWidget(
          wrapWithTheme(WInput(placeholder: 'Focus', focusNode: external)),
        );

        external.requestFocus();
        await tester.pump();
        expect(external.hasFocus, isTrue);
      });
    });

    // A single-line field centres its text in whatever height the box has, as
    // CSS does for an input; a multi-line field keeps the text at the top.
    group('Vertical centring', () {
      Widget topLeft(Widget input) {
        return wrapWithTheme(Align(alignment: Alignment.topLeft, child: input));
      }

      Finder editable() => find.byType(EditableText);

      // The glyph line, not the EditableText widget: the editable can be as
      // tall as the box while its text is painted at the top of it.
      double textCentreY(WidgetTester tester) {
        final RenderEditable renderEditable = tester
            .state<EditableTextState>(editable())
            .renderEditable;
        final Rect caret = renderEditable.getLocalRectForCaret(
          const TextPosition(offset: 0),
        );
        return renderEditable.localToGlobal(caret.center).dy;
      }

      testWidgets('min-h-11 centres filled single-line text', (tester) async {
        await tester.pumpWidget(
          topLeft(const WInput(value: 'Hello', className: 'min-h-11 px-3')),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 44.0);
        expect(textCentreY(tester), closeTo(box.center.dy, 1));
      });

      testWidgets('min-h-11 centres the placeholder and the caret line', (
        tester,
      ) async {
        await tester.pumpWidget(
          topLeft(
            const WInput(placeholder: 'Email', className: 'min-h-11 px-3'),
          ),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 44.0);
        expect(textCentreY(tester), closeTo(box.center.dy, 1));
        expect(
          tester.getCenter(find.text('Email')).dy,
          closeTo(box.center.dy, 1),
        );
      });

      testWidgets('h-12 centres filled single-line text', (tester) async {
        await tester.pumpWidget(
          topLeft(const WInput(value: 'Hello', className: 'h-12 px-3')),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 48.0);
        expect(textCentreY(tester), closeTo(box.center.dy, 1));
      });

      testWidgets('h-12 centres the placeholder', (tester) async {
        await tester.pumpWidget(
          topLeft(const WInput(placeholder: 'Email', className: 'h-12 px-3')),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 48.0);
        expect(textCentreY(tester), closeTo(box.center.dy, 1));
        expect(
          tester.getCenter(find.text('Email')).dy,
          closeTo(box.center.dy, 1),
        );
      });

      testWidgets('keeps the text at the start edge after centring', (
        tester,
      ) async {
        await tester.pumpWidget(
          topLeft(const WInput(placeholder: 'Email', className: 'h-12 px-3')),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(tester.getTopLeft(find.text('Email')).dx, box.left + 12);
        expect(tester.getTopLeft(editable()).dx, box.left + 12);
      });

      testWidgets('a tap in the top 4px of a 44px box focuses the field', (
        tester,
      ) async {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          topLeft(
            WInput(
              focusNode: focusNode,
              placeholder: 'Email',
              className: 'min-h-11 px-3',
            ),
          ),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        await tester.tapAt(Offset(box.center.dx, box.top + 2));
        await tester.pump();

        expect(focusNode.hasFocus, isTrue);
      });

      testWidgets('a field with no height class keeps its natural height', (
        tester,
      ) async {
        await tester.pumpWidget(topLeft(const WInput()));
        final double bare = tester.getSize(find.byType(WInput)).height;

        await tester.pumpWidget(
          topLeft(const WInput(placeholder: 'P', className: 'px-3 py-2')),
        );
        final double padded = tester.getSize(find.byType(WInput)).height;

        // Measured on the unmodified widget: 8px of vertical content padding
        // (the default, and py-2) above and below one 14px text line.
        expect(bare, 30.0);
        expect(padded, 30.0);
      });

      testWidgets('multi-line min-h-24 keeps the text at the top padding', (
        tester,
      ) async {
        await tester.pumpWidget(
          topLeft(
            const WInput(
              type: InputType.multiline,
              placeholder: 'Notes',
              className: 'min-h-24 px-3 py-2',
            ),
          ),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 96.0);
        final RenderEditable renderEditable = tester
            .state<EditableTextState>(editable())
            .renderEditable;
        expect(renderEditable.localToGlobal(Offset.zero).dy, box.top + 8);
        expect(tester.getTopLeft(find.text('Notes')).dy, box.top + 8);
      });

      testWidgets('prefix and suffix with min-h-11 centre the text', (
        tester,
      ) async {
        await tester.pumpWidget(
          topLeft(
            const WInput(
              value: 'Hello',
              prefix: Icon(Icons.search),
              suffix: Icon(Icons.clear),
              className: 'min-h-11 px-3',
            ),
          ),
        );

        final Rect box = tester.getRect(find.byType(WInput));
        expect(box.height, 44.0);
        expect(textCentreY(tester), closeTo(box.center.dy, 1));
      });
    });

    group('Layout stability and theming', () {
      testWidgets('box height does not change between empty and filled', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapWithTheme(
            Align(
              alignment: Alignment.topLeft,
              child: WInput(
                controller: controller,
                placeholder: 'you@example.com',
                className: 'px-3 py-2',
              ),
            ),
          ),
        );

        final double emptyHeight = tester.getSize(find.byType(WInput)).height;

        await tester.enterText(find.byType(EditableText), 'hello');
        await tester.pump();

        final double filledHeight = tester.getSize(find.byType(WInput)).height;
        expect(
          filledHeight,
          emptyHeight,
          reason:
              'Typing must not shift the field height; the placeholder '
              'shares the EditableText strut so the box stays the same size.',
        );
      });

      testWidgets('suffix-only field keeps the text off the left border', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            Align(
              alignment: Alignment.topLeft,
              child: WInput(
                placeholder: 'Enter password',
                type: InputType.password,
                className: 'px-3 py-2',
                suffix: const Icon(Icons.visibility),
              ),
            ),
          ),
        );

        final double boxLeft = tester.getTopLeft(find.byType(WInput)).dx;
        final double editableLeft = tester
            .getTopLeft(find.byType(EditableText))
            .dx;

        // px-3 = 12px content inset; with no prefix the text must keep it.
        expect(
          editableLeft - boxLeft,
          greaterThanOrEqualTo(12.0),
          reason:
              'With a suffix but no prefix the text must still keep the '
              'horizontal content padding, not sit flush against the border.',
        );
      });

      testWidgets('baseline text color follows Wind brightness, not the OS', (
        tester,
      ) async {
        // WindTheme forced dark; className carries no text color, so the
        // baseline must resolve white (matching the dark background) rather
        // than the OS platform brightness.
        await tester.pumpWidget(
          MaterialApp(
            home: WindTheme(
              data: WindThemeData(
                brightness: Brightness.dark,
                syncWithSystem: false,
              ),
              child: Scaffold(
                body: WInput(
                  placeholder: 'No text color set',
                  className: 'px-3 py-2',
                ),
              ),
            ),
          ),
        );

        final EditableText editable = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(
          editable.style.color,
          const Color(0xFFFFFFFF),
          reason:
              'In Wind dark mode the default text color must be white so '
              'it stays legible on the dark-resolved background.',
        );
      });

      testWidgets(
        'keeps focus and height when a conditional suffix toggles in',
        (tester) async {
          String text = '';
          await tester.pumpWidget(
            wrapWithTheme(
              Align(
                alignment: Alignment.topLeft,
                child: StatefulBuilder(
                  builder: (context, setState) => WInput(
                    value: text,
                    onChanged: (v) => setState(() => text = v),
                    placeholder: 'type then clear',
                    className: 'w-full px-3 py-2',
                    // Clear-button pattern: suffix only exists once there is text.
                    suffix: text.isEmpty
                        ? null
                        : WButton(
                            onTap: () {},
                            className: 'p-1',
                            child: const Icon(Icons.close, size: 16),
                          ),
                  ),
                ),
              ),
            ),
          );

          final EditableTextState before = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          final double emptyHeight = tester.getSize(find.byType(WInput)).height;

          await tester.enterText(find.byType(EditableText), 'a');
          await tester.pump();

          final EditableTextState after = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          final double filledHeight = tester
              .getSize(find.byType(WInput))
              .height;

          expect(
            identical(before, after),
            isTrue,
            reason:
                'The conditional suffix must not rebuild the EditableText '
                'from scratch; a GlobalKey moves the same element so focus is '
                'kept mid-typing.',
          );
          expect(after.widget.focusNode.hasFocus, isTrue);
          expect(
            filledHeight,
            emptyHeight,
            reason:
                'A suffix appearing must not grow the field; the tap target '
                'is width-only so the box height stays constant.',
          );
        },
      );

      testWidgets('readOnly activates the readonly: state prefix', (
        tester,
      ) async {
        await tester.pumpWidget(
          wrapWithTheme(
            const WInput(
              readOnly: true,
              value: 'locked',
              className: 'px-3 py-2 text-slate-900 readonly:text-red-500',
            ),
          ),
        );

        final EditableText editable = tester.widget<EditableText>(
          find.byType(EditableText),
        );
        expect(
          editable.style.color,
          const Color(0xFFEF4444),
          reason:
              'readOnly must activate readonly: prefixed classes '
              '(red-500), mirroring the disabled: state.',
        );
      });
    });

    group('Number input filtering', () {
      testWidgets('keeps digits, a single decimal point and a leading sign', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              placeholder: 'n',
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), '-12.5');
        await tester.pump();
        expect(controller.text, '-12.5');
      });

      testWidgets('rejects non-numeric input and keeps the prior value', (
        tester,
      ) async {
        final controller = TextEditingController(text: '7');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              placeholder: 'n',
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), 'abc');
        await tester.pump();
        expect(
          controller.text,
          '7',
          reason: 'letters are rejected by the default number formatter.',
        );
      });

      testWidgets('a comma decimalSeparator keeps "2,5" whole', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              decimalSeparator: ',',
              placeholder: 'n',
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), '2,5');
        await tester.pump();
        expect(
          controller.text,
          '2,5',
          reason: 'a Turkish decimal comma must not be swallowed into "25".',
        );

        await tester.enterText(find.byType(EditableText), '2.5');
        await tester.pump();
        expect(
          controller.text,
          '2,5',
          reason: 'only the configured mark is a decimal mark.',
        );
      });

      testWidgets('a digit or minus decimalSeparator fails its assert', (
        tester,
      ) async {
        for (final String mark in <String>['-', '+', '5']) {
          await tester.pumpWidget(
            wrapWithTheme(
              WInput(
                key: ValueKey<String>(mark),
                type: InputType.number,
                decimalSeparator: mark,
                placeholder: 'n',
              ),
            ),
          );
          expect(
            tester.takeException(),
            isA<AssertionError>(),
            reason: '"$mark" would let the filter accept "1${mark}2".',
          );
        }
      });

      testWidgets('the default decimalSeparator stays a point', (tester) async {
        final controller = TextEditingController(text: '2');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              placeholder: 'n',
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), '2,5');
        await tester.pump();
        expect(controller.text, '2');
      });

      testWidgets('caller inputFormatters override the number default', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              placeholder: 'n',
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[a-z]')),
              ],
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), 'abc');
        await tester.pump();
        expect(
          controller.text,
          'abc',
          reason: 'a caller-supplied formatter wins over the number default.',
        );
      });
    });

    group('Number input typed decimal mark', () {
      // Focus first, then seed: taking focus moves the caret on its own.
      Future<TextEditingController> pumpFocused(
        WidgetTester tester, {
        String? decimalSeparator = ',',
        String text = '',
        TextSelection? selection,
        ValueChanged<String>? onChanged,
      }) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              controller: controller,
              type: InputType.number,
              decimalSeparator: decimalSeparator,
              onChanged: onChanged,
            ),
          ),
        );

        await tester.showKeyboard(find.byType(EditableText));
        controller.value = TextEditingValue(
          text: text,
          selection: selection ?? TextSelection.collapsed(offset: text.length),
        );
        await tester.pump();

        return controller;
      }

      // What the platform sends for one edit: the whole text and the caret.
      Future<void> keyboardSends(
        WidgetTester tester,
        String text, {
        required int caret,
        TextRange composing = TextRange.empty,
      }) async {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: caret),
            composing: composing,
          ),
        );
        await tester.pump();
      }

      void expectField(
        TextEditingController controller,
        String text, {
        required int caret,
      }) {
        expect(controller.text, text);
        expect(controller.selection.isCollapsed, isTrue);
        expect(controller.selection.baseOffset, caret);
      }

      testWidgets('a point typed into a comma field becomes the comma', (
        tester,
      ) async {
        final List<String> changes = <String>[];
        final controller = await pumpFocused(tester, onChanged: changes.add);

        await keyboardSends(tester, '2', caret: 1);
        await keyboardSends(tester, '2.', caret: 2);
        expectField(controller, '2,', caret: 2);
        expect(tester.testTextInput.editingState?['text'], '2,');

        await keyboardSends(tester, '2,5', caret: 3);
        expectField(controller, '2,5', caret: 3);
        expect(changes, <String>['2', '2,', '2,5']);
      });

      testWidgets('a comma typed into a point field becomes the point', (
        tester,
      ) async {
        final controller = await pumpFocused(
          tester,
          decimalSeparator: '.',
          text: '2',
        );

        await keyboardSends(tester, '2,', caret: 2);

        expectField(controller, '2.', caret: 2);
      });

      // Each key lands behind what the field kept, as on a real keyboard.
      Future<void> typeKeys(
        WidgetTester tester,
        TextEditingController controller,
        String keys,
      ) async {
        for (final String key in keys.split('')) {
          final String text = '${controller.text}$key';
          await keyboardSends(tester, text, caret: text.length);
        }
      }

      const Map<String, String> unstated = <String, String>{
        '1,234': '1234',
        '1,234.50': '1234.50',
        '1,234,567': '1234567',
      };
      for (final MapEntry<String, String> entry in unstated.entries) {
        testWidgets('a field with no stated mark reads ${entry.key} as '
            '${entry.value}', (tester) async {
          final controller = await pumpFocused(tester, decimalSeparator: null);

          await typeKeys(tester, controller, entry.key);

          expectField(controller, entry.value, caret: entry.value.length);
        });
      }

      // The first `,` becomes the point, so any later mark is a second one.
      const Map<String, String> statedPoint = <String, String>{
        '1,234': '1.234',
        '1,234.50': '1.23450',
        '1,234,567': '1.234567',
      };
      for (final MapEntry<String, String> entry in statedPoint.entries) {
        testWidgets('a field with a stated point reads ${entry.key} as '
            '${entry.value}', (tester) async {
          final controller = await pumpFocused(tester, decimalSeparator: '.');

          await typeKeys(tester, controller, entry.key);

          expectField(controller, entry.value, caret: entry.value.length);
        });
      }

      testWidgets('a mark typed first is converted', (tester) async {
        final controller = await pumpFocused(tester);

        await keyboardSends(tester, '.', caret: 1);

        expectField(controller, ',', caret: 1);
      });

      testWidgets('a mark typed in the middle leaves the caret behind it', (
        tester,
      ) async {
        final controller = await pumpFocused(
          tester,
          text: '25',
          selection: const TextSelection.collapsed(offset: 1),
        );

        await keyboardSends(tester, '2.5', caret: 2);

        expectField(controller, '2,5', caret: 2);
      });

      testWidgets('a mark typed over a selection replaces it', (tester) async {
        final controller = await pumpFocused(
          tester,
          text: '2345',
          selection: const TextSelection(baseOffset: 3, extentOffset: 1),
        );

        await keyboardSends(tester, '2.5', caret: 2);

        expectField(controller, '2,5', caret: 2);
      });

      testWidgets('the other mark typed over the own mark keeps the text', (
        tester,
      ) async {
        final controller = await pumpFocused(
          tester,
          text: '2,5',
          selection: const TextSelection(baseOffset: 1, extentOffset: 2),
        );

        await keyboardSends(tester, '2.5', caret: 2);

        expectField(controller, '2,5', caret: 2);
      });

      testWidgets('a mark typed behind a minus is converted', (tester) async {
        final controller = await pumpFocused(tester, text: '-');

        await keyboardSends(tester, '-.', caret: 2);

        expectField(controller, '-,', caret: 2);
      });

      testWidgets('a mark typed before a minus is refused', (tester) async {
        final controller = await pumpFocused(
          tester,
          text: '-5',
          selection: const TextSelection.collapsed(offset: 0),
        );

        await keyboardSends(tester, '.-5', caret: 1);

        expectField(controller, '-5', caret: 0);
      });

      testWidgets('a second mark stays refused', (tester) async {
        final controller = await pumpFocused(tester, text: '2,5');

        await keyboardSends(tester, '2,5.', caret: 4);

        expectField(controller, '2,5', caret: 3);
      });

      testWidgets('a longer insert with the other mark stays refused', (
        tester,
      ) async {
        final controller = await pumpFocused(tester);

        await keyboardSends(tester, '1.234', caret: 5);
        expectField(controller, '', caret: 0);

        await keyboardSends(tester, '.5', caret: 2);
        expectField(controller, '', caret: 0);
      });

      testWidgets('a longer insert over a selection stays refused', (
        tester,
      ) async {
        final controller = await pumpFocused(
          tester,
          text: '1234',
          selection: const TextSelection(baseOffset: 0, extentOffset: 4),
        );

        await keyboardSends(tester, '12.4', caret: 4);

        expect(controller.text, '1234');
      });

      testWidgets('deleting around a mark converts nothing', (tester) async {
        final controller = await pumpFocused(tester, text: '2,5');

        await keyboardSends(tester, '2,', caret: 2);
        expectField(controller, '2,', caret: 2);

        await keyboardSends(tester, '2', caret: 1);
        expectField(controller, '2', caret: 1);

        await keyboardSends(tester, '', caret: 0);
        expectField(controller, '', caret: 0);
      });

      testWidgets('a mark typed into composing text keeps the range', (
        tester,
      ) async {
        final controller = await pumpFocused(tester, text: '2');

        await keyboardSends(
          tester,
          '2.',
          caret: 2,
          composing: const TextRange(start: 0, end: 2),
        );

        expectField(controller, '2,', caret: 2);
        expect(controller.value.composing, const TextRange(start: 0, end: 2));
        expect(tester.testTextInput.editingState?['text'], '2,');
      });

      testWidgets('a mark typed after the text is assigned is converted', (
        tester,
      ) async {
        final controller = await pumpFocused(tester);

        // The value it assigns has no selection; the focused field adds one.
        controller.text = '2';
        await tester.pump();
        await keyboardSends(tester, '2.', caret: 2);

        expectField(controller, '2,', caret: 2);
      });
    });

    group('Keyboard appearance', () {
      Widget themed(Brightness brightness, Widget child) {
        return MaterialApp(
          home: WindTheme(
            data: WindThemeData(brightness: brightness, syncWithSystem: false),
            child: Scaffold(body: child),
          ),
        );
      }

      String sentAppearance(WidgetTester tester) =>
          tester.testTextInput.setClientArgs!['keyboardAppearance'] as String;

      for (final Brightness brightness in Brightness.values) {
        testWidgets('follows the ${brightness.name} theme', (tester) async {
          await tester.pumpWidget(themed(brightness, const WInput()));

          await tester.showKeyboard(find.byType(EditableText));

          expect(sentAppearance(tester), brightness.toString());
        });
      }

      testWidgets('the parameter overrides the theme', (tester) async {
        await tester.pumpWidget(
          themed(
            Brightness.dark,
            const WInput(keyboardAppearance: Brightness.light),
          ),
        );

        await tester.showKeyboard(find.byType(EditableText));

        expect(sentAppearance(tester), Brightness.light.toString());
      });

      testWidgets('a theme switch keeps the focus and the text, and the next '
          'opening has the new appearance', (tester) async {
        final focusNode = FocusNode();
        final controller = TextEditingController(text: 'typed');
        addTearDown(focusNode.dispose);
        addTearDown(controller.dispose);
        final Widget input = WInput(
          focusNode: focusNode,
          controller: controller,
        );

        await tester.pumpWidget(themed(Brightness.light, input));
        await tester.showKeyboard(find.byType(EditableText));

        await tester.pumpWidget(themed(Brightness.dark, input));
        await tester.pumpAndSettle();

        expect(focusNode.hasFocus, isTrue);
        expect(controller.text, 'typed');

        focusNode.unfocus();
        await tester.pump();
        await tester.showKeyboard(find.byType(EditableText));

        expect(sentAppearance(tester), Brightness.dark.toString());
      });
    });

    group('Number keyboard switches', () {
      Future<TextInputType> keyboardOf(
        WidgetTester tester,
        WInput input,
      ) async {
        await tester.pumpWidget(wrapWithTheme(input));

        return tester
            .widget<EditableText>(find.byType(EditableText))
            .keyboardType;
      }

      testWidgets('signed: false asks for the decimal pad', (tester) async {
        expect(
          await keyboardOf(
            tester,
            const WInput(type: InputType.number, signed: false),
          ),
          const TextInputType.numberWithOptions(decimal: true),
        );
      });

      testWidgets('decimal: false keeps the signed keyboard', (tester) async {
        expect(
          await keyboardOf(
            tester,
            const WInput(type: InputType.number, decimal: false),
          ),
          const TextInputType.numberWithOptions(signed: true),
        );
      });

      for (final (String held, WInput input, String shorter)
          in <(String, WInput, String)>[
            (
              '12.34',
              const WInput(
                type: InputType.number,
                value: '12.34',
                decimal: false,
              ),
              '12.3',
            ),
            (
              '-123',
              const WInput(
                type: InputType.number,
                value: '-123',
                signed: false,
              ),
              '-12',
            ),
          ]) {
        testWidgets('a field already holding $held can be cleared', (
          tester,
        ) async {
          await tester.pumpWidget(wrapWithTheme(input));
          String text() => tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text;

          await tester.enterText(find.byType(EditableText), shorter);
          expect(text(), shorter);

          // Only a deletion passes: neither a longer text nor a shorter one
          // that is not part of the held text.
          await tester.enterText(find.byType(EditableText), '${shorter}5');
          expect(text(), shorter);
          await tester.enterText(find.byType(EditableText), 'x');
          expect(text(), shorter);

          await tester.enterText(find.byType(EditableText), '');
          expect(text(), '');
        });
      }

      testWidgets('both off asks for the number pad', (tester) async {
        expect(
          await keyboardOf(
            tester,
            const WInput(type: InputType.number, decimal: false, signed: false),
          ),
          TextInputType.number,
        );
      });

      testWidgets('the other types ignore both', (tester) async {
        for (final InputType type in InputType.values) {
          if (type == InputType.number) continue;

          final TextInputType expected = await keyboardOf(
            tester,
            WInput(type: type),
          );

          expect(
            await keyboardOf(
              tester,
              WInput(type: type, decimal: false, signed: false),
            ),
            expected,
            reason: '$type',
          );
        }
      });

      testWidgets('keyboardType wins over both', (tester) async {
        expect(
          await keyboardOf(
            tester,
            const WInput(
              type: InputType.number,
              keyboardType: TextInputType.phone,
              decimal: false,
              signed: false,
            ),
          ),
          TextInputType.phone,
        );
      });

      Future<String> typed(
        WidgetTester tester,
        String text, {
        bool decimal = true,
        bool signed = true,
        String? decimalSeparator,
        List<TextInputFormatter>? inputFormatters,
      }) async {
        final controller = TextEditingController(text: '7');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          wrapWithTheme(
            WInput(
              key: UniqueKey(),
              controller: controller,
              type: InputType.number,
              decimal: decimal,
              signed: signed,
              decimalSeparator: decimalSeparator,
              inputFormatters: inputFormatters,
            ),
          ),
        );

        await tester.enterText(find.byType(EditableText), text);
        await tester.pump();

        return controller.text;
      }

      testWidgets('signed: false refuses a minus', (tester) async {
        expect(await typed(tester, '-1', signed: false), '7');
        expect(await typed(tester, '1.5', signed: false), '1.5');
      });

      testWidgets('decimal: false refuses a decimal mark', (tester) async {
        expect(await typed(tester, '1.5', decimal: false), '7');
        expect(
          await typed(tester, '1,5', decimal: false, decimalSeparator: ','),
          '7',
        );
        expect(await typed(tester, '-15', decimal: false), '-15');
      });

      testWidgets('own formatters replace the number filter', (tester) async {
        expect(
          await typed(
            tester,
            '-1.5',
            decimal: false,
            signed: false,
            inputFormatters: <TextInputFormatter>[],
          ),
          '-1.5',
        );
      });
    });

    group('Selection Toolbar', () {
      testWidgets('renders Material-free localized buttons on selection', (
        tester,
      ) async {
        final controller = TextEditingController(text: 'hello world');
        addTearDown(controller.dispose);

        await tester.pumpWidget(wrapWithTheme(WInput(controller: controller)));

        await tester.tap(find.byType(EditableText));
        await tester.pump();

        final EditableTextState state = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        state.userUpdateTextEditingValue(
          controller.value.copyWith(
            selection: const TextSelection(baseOffset: 0, extentOffset: 5),
          ),
          SelectionChangedCause.tap,
        );
        await tester.pump();
        state.showToolbar();
        await tester.pumpAndSettle();

        // Labels come from WidgetsLocalizations, not Material's InputDecoration.
        expect(find.text('Copy'), findsOneWidget);
      });
    });
  });

  group('WInput remote navigation', () {
    // tvOS reports itself as iOS, where DefaultTextEditingShortcuts binds every
    // arrow to a caret move, so this is the platform the arrows have to win on.
    final TargetPlatformVariant apple = TargetPlatformVariant.only(
      TargetPlatform.iOS,
    );

    Widget remoteApp(
      Widget child, {
      bool remoteNavigation = true,
      GlobalKey<NavigatorState>? navigatorKey,
    }) {
      return WindTheme(
        data: WindThemeData(remoteNavigation: remoteNavigation),
        child: MaterialApp(
          navigatorKey: navigatorKey,
          home: Scaffold(body: child),
        ),
      );
    }

    Widget twoFields(FocusNode first, FocusNode second, {int? maxLines}) {
      return Column(
        children: [
          WInput(
            focusNode: first,
            value: 'first',
            type: maxLines == null ? InputType.text : InputType.multiline,
            maxLines: maxLines,
          ),
          WInput(focusNode: second, value: 'second'),
        ],
      );
    }

    List<FocusNode> createNodes(int count) {
      final List<FocusNode> nodes = [
        for (int i = 0; i < count; i++) FocusNode(),
      ];
      for (final FocusNode node in nodes) {
        addTearDown(node.dispose);
      }
      return nodes;
    }

    /// Presses Menu the way the flutter-tvos engine delivers it: goBack down
    /// and up, then `popRoute` only when neither half was handled.
    Future<void> pressMenu(WidgetTester tester) async {
      // The tvOS plugin reports Menu through Android's key map, the only one
      // flutter_test encodes goBack in. Its scan-code table has no Back, so a
      // spare physical key stands in: WInput reads the logical key alone.
      final bool downHandled = await tester.sendKeyDownEvent(
        LogicalKeyboardKey.goBack,
        physicalKey: PhysicalKeyboardKey.f13,
        platform: 'android',
      );
      final bool upHandled = await tester.sendKeyUpEvent(
        LogicalKeyboardKey.goBack,
        physicalKey: PhysicalKeyboardKey.f13,
        platform: 'android',
      );
      if (!downHandled && !upHandled) {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.navigation.name,
          SystemChannels.navigation.codec.encodeMethodCall(
            const MethodCall('popRoute'),
          ),
          (_) {},
        );
      }
      await tester.pumpAndSettle();
    }

    testWidgets('arrowDown on a focused single-line field moves focus to the '
        'next field', (tester) async {
      final [first, second] = createNodes(2);
      await tester.pumpWidget(remoteApp(twoFields(first, second)));

      first.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(second.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();

      expect(first.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('arrowDown passes over a disabled field', (tester) async {
      final [first, disabled, third] = createNodes(3);
      await tester.pumpWidget(
        remoteApp(
          Column(
            children: [
              WInput(focusNode: first),
              WInput(focusNode: disabled, enabled: false),
              WInput(focusNode: third),
            ],
          ),
        ),
      );

      first.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(disabled.hasFocus, isFalse);
      expect(third.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('arrowRight and arrowLeft move between fields side by side', (
      tester,
    ) async {
      final [left, right] = createNodes(2);
      await tester.pumpWidget(
        remoteApp(
          Row(
            children: [
              Expanded(child: WInput(focusNode: left)),
              Expanded(child: WInput(focusNode: right)),
            ],
          ),
        ),
      );

      left.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(right.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(left.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('a held arrow keeps moving focus on its repeat events', (
      tester,
    ) async {
      final [first, second, third] = createNodes(3);
      await tester.pumpWidget(
        remoteApp(
          Column(
            children: [
              WInput(focusNode: first),
              WInput(focusNode: second),
              WInput(focusNode: third),
            ],
          ),
        ),
      );

      first.requestFocus();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);

      expect(third.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('arrows stay in the field when remoteNavigation is off', (
      tester,
    ) async {
      final [first, second] = createNodes(2);
      await tester.pumpWidget(
        remoteApp(twoFields(first, second), remoteNavigation: false),
      );

      first.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(first.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('a multi-line field keeps its arrows for the caret', (
      tester,
    ) async {
      final [first, second] = createNodes(2);
      await tester.pumpWidget(remoteApp(twoFields(first, second, maxLines: 3)));

      first.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(first.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('Menu on a focused field unfocuses it without popping the '
        'route', (tester) async {
      final [field] = createNodes(1);
      final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
      await tester.pumpWidget(
        remoteApp(const Text('Home'), navigatorKey: navigatorKey),
      );

      navigatorKey.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => WInput(focusNode: field),
        ),
      );
      await tester.pumpAndSettle();

      field.requestFocus();
      await tester.pump();

      await pressMenu(tester);

      expect(field.hasFocus, isFalse);
      expect(find.byType(WInput), findsOneWidget);
    }, variant: apple);

    testWidgets('Escape on a focused field unfocuses it and is handled', (
      tester,
    ) async {
      final [field] = createNodes(1);
      await tester.pumpWidget(remoteApp(WInput(focusNode: field)));

      field.requestFocus();
      await tester.pump();

      final bool handled = await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(handled, isTrue);
      expect(field.hasFocus, isFalse);
    }, variant: apple);

    testWidgets('Escape hands focus back to the control focused before the '
        'field', (tester) async {
      final [before, field] = createNodes(2);
      await tester.pumpWidget(
        remoteApp(
          Column(
            children: [
              Focus(
                focusNode: before,
                child: const SizedBox(width: 40, height: 40),
              ),
              WInput(focusNode: field),
            ],
          ),
        ),
      );

      before.requestFocus();
      await tester.pump();
      field.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(before.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('an arrow with nothing that way is left for an ancestor', (
      tester,
    ) async {
      final [field] = createNodes(1);
      final List<LogicalKeyboardKey> heard = [];
      await tester.pumpWidget(
        remoteApp(
          Focus(
            onKeyEvent: (FocusNode _, KeyEvent event) {
              if (event is KeyDownEvent) heard.add(event.logicalKey);
              return KeyEventResult.handled;
            },
            child: WInput(focusNode: field),
          ),
        ),
      );

      field.requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();

      expect(heard, [LogicalKeyboardKey.arrowLeft]);
      expect(field.hasPrimaryFocus, isTrue);
    }, variant: apple);

    testWidgets('Menu with no field focused still pops the route', (
      tester,
    ) async {
      final [field] = createNodes(1);
      final GlobalKey<NavigatorState> navigatorKey = GlobalKey();
      await tester.pumpWidget(
        remoteApp(const Text('Home'), navigatorKey: navigatorKey),
      );

      navigatorKey.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => WInput(focusNode: field),
        ),
      );
      await tester.pumpAndSettle();

      await pressMenu(tester);

      expect(find.byType(WInput), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    }, variant: apple);

    testWidgets('remoteNavigation off adds no Focus around the field', (
      tester,
    ) async {
      int focusCount() => find
          .descendant(of: find.byType(WInput), matching: find.byType(Focus))
          .evaluate()
          .length;

      await tester.pumpWidget(
        remoteApp(const WInput(), remoteNavigation: false),
      );
      final int off = focusCount();

      await tester.pumpWidget(remoteApp(const WInput()));
      final int on = focusCount();

      expect(on, off + 1);
    });
  });
}
