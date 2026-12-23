import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class ZIndexHoverExamplePage extends StatelessWidget {
  const ZIndexHoverExamplePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'Paint Order and Hover',
      description: 'hover:z-10 raises an in-flow child of a relative box over its neighbours while the pointer is on it.',
      gradient: 'from-violet-600 to-purple-700',
      children: [
        ExampleSection(
          title: 'Raised on Hover',
          description: 'Every card grows on hover. With hover:z-10 it is painted over the cards on both sides.',
          child: WDiv(
            className: 'relative flex gap-2 py-4',
            children: const [
              _HoverCard(
                raise: 'hover:z-10',
                tone: 'bg-indigo-600',
                label: '1',
              ),
              _HoverCard(
                raise: 'hover:z-10',
                tone: 'bg-purple-600',
                label: '2',
              ),
              _HoverCard(raise: 'hover:z-10', tone: 'bg-pink-600', label: '3'),
            ],
          ),
        ),
        ExampleSection(
          title: 'List Order',
          description: 'Without a z-* the card after it in the list stays on top, so the grown card goes under its neighbour.',
          child: WDiv(
            className: 'relative flex gap-2 py-4',
            children: const [
              _HoverCard(raise: '', tone: 'bg-indigo-600', label: '1'),
              _HoverCard(raise: '', tone: 'bg-purple-600', label: '2'),
              _HoverCard(raise: '', tone: 'bg-pink-600', label: '3'),
            ],
          ),
        ),
      ],
    );
  }
}

/// Builds its `WDiv` directly, so the `relative` box orders the card itself.
class _HoverCard extends StatelessWidget {
  final String raise;
  final String tone;
  final String label;

  const _HoverCard({
    required this.raise,
    required this.tone,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return WDiv(
      className:
          '''
        $raise hover:scale-125 w-20 h-28 rounded-lg shadow-md
        $tone dark:border dark:border-white/20
        flex items-center justify-center
      ''',
      child: WText(label, className: 'text-white font-bold'),
    );
  }
}
