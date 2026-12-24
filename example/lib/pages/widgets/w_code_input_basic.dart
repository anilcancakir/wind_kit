import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class WCodeInputBasicExamplePage extends StatefulWidget {
  const WCodeInputBasicExamplePage({super.key});

  @override
  State<WCodeInputBasicExamplePage> createState() =>
      _WCodeInputBasicExamplePageState();
}

class _WCodeInputBasicExamplePageState
    extends State<WCodeInputBasicExamplePage> {
  static const String _expected = '482917';

  final TextEditingController _code = TextEditingController();
  final FocusNode _focus = FocusNode();

  String? _message;
  bool _refused = false;
  bool _sending = false;

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'WCodeInput',
      description:
          'A one-time code drawn as boxes over one real text field. Type it, '
          'paste it, or take it from a message.',
      gradient: 'from-emerald-500 to-teal-600',
      children: [
        ExampleSection(
          title: 'Verification',
          description: 'The code is $_expected. Any other code is refused.',
          child: WDiv(
            className: 'flex flex-col gap-3',
            children: [
              WCodeInput(
                controller: _code,
                focusNode: _focus,
                semanticLabel: 'Verification code',
                invalid: _refused,
                disabled: _sending,
                onChanged: (_) => setState(() {
                  _refused = false;
                  _message = null;
                }),
                onCompleted: _verify,
              ),
              WText(
                _message ?? (_sending ? 'Checking...' : ''),
                className: 'text-sm text-gray-600 dark:text-gray-400',
              ),
            ],
          ),
        ),
        const ExampleSection(
          title: 'Four Digits, Custom Classes',
          description: 'The row, the boxes, the digits and the caret.',
          child: WCodeInput(
            length: 4,
            semanticLabel: 'PIN',
            className: 'flex flex-row w-full gap-3',
            boxClassName: '''
              flex-1 h-16 rounded-xl bg-gray-100 dark:bg-gray-800
              focus:ring-2 focus:ring-emerald-500 dark:focus:ring-emerald-400
            ''',
            digitClassName: 'text-3xl font-bold text-gray-900 dark:text-white',
            caretClassName:
                'w-[2px] h-8 bg-emerald-600 dark:bg-emerald-400 animate-pulse',
          ),
        ),
        const ExampleSection(
          title: 'Disabled',
          description: 'No focus and no typing.',
          child: WCodeInput(value: '12', disabled: true),
        ),
      ],
    );
  }

  /// Stands in for a server check.
  Future<void> _verify(String code) async {
    setState(() => _sending = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    setState(() {
      _sending = false;
      _refused = code != _expected;
      _message = _refused ? 'That code is wrong.' : 'Verified.';
    });
    if (!_refused) return;

    _code.clear();
    // Disabling dropped the focus, and the field takes it again only once the
    // frame has enabled it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }
}
