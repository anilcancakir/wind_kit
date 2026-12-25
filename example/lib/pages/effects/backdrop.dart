import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class BackdropExamplePage extends StatelessWidget {
  const BackdropExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'Backdrop Filters',
      description:
          'backdrop-blur and backdrop-saturate filter what is painted behind '
          'a box, inside its rounded corners.',
      gradient: 'from-sky-500 to-emerald-500',
      children: [
        ExampleSection(
          title: 'Blur Steps',
          description: 'A translucent background over the filtered backdrop.',
          child: const _Stage(
            classNames: [
              'backdrop-blur-none',
              'backdrop-blur-sm',
              'backdrop-blur-md',
              'backdrop-blur-xl',
              'backdrop-blur-[2px]',
            ],
          ),
        ),
        ExampleSection(
          title: 'Saturation',
          description: 'A percentage, or a factor between square brackets.',
          child: const _Stage(
            classNames: [
              'backdrop-saturate-0',
              'backdrop-saturate-200',
              'backdrop-blur-md backdrop-saturate-[1.9]',
            ],
          ),
        ),
      ],
    );
  }
}

/// Glass tiles over a colourful surface, so there is something to filter.
class _Stage extends StatelessWidget {
  final List<String> classNames;

  const _Stage({required this.classNames});

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className:
          'wrap gap-3 p-4 rounded-xl '
          'bg-gradient-to-r from-rose-500 to-sky-500',
      children: [
        for (final String classes in classNames)
          WDiv(
            className:
                '''
              w-32 h-20 p-2 rounded-2xl flex items-center justify-center
              bg-white/30 dark:bg-slate-900/40 $classes
            ''',
            child: WText(
              classes,
              className: 'font-mono text-xs text-center text-slate-900 dark:text-white',
            ),
          ),
      ],
    );
  }
}
