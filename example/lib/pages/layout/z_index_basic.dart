import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class ZIndexBasicExamplePage extends StatelessWidget {
  const ZIndexBasicExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'Z-Index',
      description: 'z-{n} sets the paint order inside a relative box. Higher values render above lower ones.',
      gradient: 'from-violet-600 to-purple-700',
      children: [
        ExampleSection(
          title: 'Basic Usage',
          description: 'Three overlapping boxes, listed from the top one down. The z-index decides the order.',
          child: WDiv(
            className: 'relative h-40',
            children: [
              _zBox(
                'absolute top-[60px] left-[80px] z-20 bg-green-500',
                'z-20',
              ),
              _zBox('absolute top-[30px] left-[40px] z-10 bg-red-500', 'z-10'),
              _zBox('absolute top-0 left-0 z-0 bg-blue-500', 'z-0'),
            ],
          ),
        ),
        ExampleSection(
          title: 'Copy Over a Scrim',
          description: 'The copy is in the flow, so it sizes the box. relative paints it over the scrim before it.',
          child: WDiv(
            className: 'relative rounded-xl overflow-hidden bg-amber-300 dark:bg-amber-600',
            children: const [
              WDiv(className: 'absolute inset-0 bg-black/60'),
              WDiv(
                className: 'relative flex flex-col gap-1 p-6',
                children: [
                  WText(
                    'Night Train',
                    className: 'text-xl font-bold text-white',
                  ),
                  WText('Drama, 2 h 14 min', className: 'text-sm text-white'),
                ],
              ),
            ],
          ),
        ),
        ExampleSection(
          title: 'Quick Reference',
          description: 'Six standard stops cover most UI needs. Use bracket syntax for exact integers.',
          child: WDiv(
            className: 'flex flex-col gap-1',
            children: const [
              _RefRow(cls: 'z-0', value: '0'),
              _RefRow(cls: 'z-10', value: '10'),
              _RefRow(cls: 'z-20', value: '20'),
              _RefRow(cls: 'z-30', value: '30'),
              _RefRow(cls: 'z-40', value: '40'),
              _RefRow(cls: 'z-50', value: '50'),
              _RefRow(cls: 'z-auto', value: 'null (resets)'),
            ],
          ),
        ),
        ExampleSection(
          title: 'Arbitrary Values',
          description: 'z-[N] accepts any integer, positive or negative.',
          child: WDiv(
            className: 'flex flex-col gap-1',
            children: const [
              _RefRow(cls: 'z-[100]', value: '100'),
              _RefRow(cls: 'z-[9999]', value: '9999 (above modals)'),
              _RefRow(cls: 'z-[-1]', value: '-1 (behind)'),
            ],
          ),
        ),
        ExampleSection(
          title: 'Custom Theme Tokens',
          description: 'Add named z-index tokens via WindThemeData.zIndices.',
          child: _CodeBlock(
            code:
                'WindThemeData(\n'
                '  zIndices: {\n'
                '    "modal": 9999,\n'
                '    "popover": 5000,\n'
                '  },\n'
                ')\n\n'
                '// Then use: z-modal, z-popover',
          ),
        ),
      ],
    );
  }
}

/// A `WDiv` and not a widget of its own: the box reads the position and the
/// `z-*` of its `absolute` children from the className they expose.
WDiv _zBox(String place, String label) {
  return WDiv(
    className:
        '''
      $place w-24 h-24 rounded-lg
      flex items-center justify-center
      shadow-lg
    ''',
    child: WText(label, className: 'text-white font-mono font-bold'),
  );
}

class _RefRow extends StatelessWidget {
  final String cls;
  final String value;

  const _RefRow({required this.cls, required this.value});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: '''
        flex flex-row items-center justify-between
        px-3 py-2 rounded-md
        bg-slate-50 dark:bg-slate-700/40
      ''',
      children: [
        WText(
          cls,
          className: 'font-mono text-sm text-violet-700 dark:text-violet-400',
        ),
        WText(
          value,
          className: 'font-mono text-sm text-slate-600 dark:text-slate-300',
        ),
      ],
    );
  }
}

class _CodeBlock extends StatelessWidget {
  final String code;

  const _CodeBlock({required this.code});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: '''
        p-4 rounded-lg font-mono text-xs
        bg-slate-900 dark:bg-slate-950
        text-emerald-400
        overflow-x-auto
      ''',
      child: WText(code, className: 'whitespace-pre text-emerald-400'),
    );
  }
}
