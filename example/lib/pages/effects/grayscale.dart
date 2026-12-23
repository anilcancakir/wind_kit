import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class GrayscaleExamplePage extends StatelessWidget {
  const GrayscaleExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'Grayscale',
      description:
          'grayscale draws the entire element without its colour: background, '
          'border, shadow and children.',
      gradient: 'from-rose-500 to-amber-500',
      children: [
        ExampleSection(
          title: 'Basic Usage',
          description:
              'Full, half and none. The amount is a number from 0 to 1.',
          child: WDiv(
            className: 'wrap gap-3',
            children: const [
              _Tile(cls: 'grayscale-0'),
              _Tile(cls: 'grayscale-[0.5]'),
              _Tile(cls: 'grayscale'),
              _Tile(cls: 'grayscale opacity-60'),
            ],
          ),
        ),
        ExampleSection(
          title: 'Interactive States',
          description: 'With duration-300 the colour comes back over time.',
          child: WAnchor(
            onTap: () {},
            child: const _Tile(cls: 'grayscale hover:grayscale-0 duration-300'),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final String cls;

  const _Tile({required this.cls});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className: 'flex flex-col gap-2 items-start',
      children: [
        WDiv(
          className:
              '''
            w-20 h-20 rounded-lg flex items-center justify-center
            bg-gradient-to-br from-rose-500 to-amber-400 $cls
          ''',
          child: const WIcon(
            Icons.local_movies,
            className: 'text-3xl text-sky-300',
          ),
        ),
        WText(
          cls,
          className: 'font-mono text-xs text-slate-700 dark:text-slate-300',
        ),
      ],
    );
  }
}
