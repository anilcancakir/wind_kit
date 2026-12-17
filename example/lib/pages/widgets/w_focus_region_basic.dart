import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class WFocusRegionBasicExamplePage extends StatelessWidget {
  const WFocusRegionBasicExamplePage({super.key});

  static const List<String> _continueWatching = [
    'The Long Night',
    'Harbour Lights',
    'Northern Line',
    'Glass Garden',
    'Last Orders',
    'Paper Moons',
    'Silver Coast',
  ];

  static const List<String> _trending = [
    'Quiet Hours',
    'Red Meridian',
    'Small Rooms',
    'High Tide',
    'Open Water',
    'Dust and Gold',
    'Night Ferry',
  ];

  static const List<String> _menu = ['Home', 'Movies', 'Series', 'Settings'];

  static const String _cardCls = '''
    w-36 h-24 p-3 rounded-lg
    bg-slate-100 dark:bg-slate-800
    border border-slate-200 dark:border-slate-700
    focus:ring-2 focus:ring-blue-500 focus:ring-offset-2
    flex flex-col justify-end
  ''';

  static const String _menuItemCls = '''
    px-4 py-2 rounded-md
    text-slate-700 dark:text-slate-300
    focus:bg-blue-50 dark:focus:bg-blue-900
    focus:text-blue-700 dark:focus:text-blue-200
  ''';

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      title: 'WFocusRegion',
      description:
          'Remembers the focused control of each area and gives focus back to it '
          'when the keyboard or a remote returns.',
      gradient: 'from-sky-500 to-blue-600',
      children: [
        ExampleSection(
          title: 'Rows That Remember',
          description:
              'Press Tab until a card is focused, then use the arrow keys. Move '
              'along a row, go Down to '
              'the next row and Up again: focus returns to the card you left, not '
              'the one closest to you.',
          child: WDiv(
            className: 'flex flex-col gap-6',
            children: [
              _row('Continue Watching', 'example/continue', _continueWatching),
              _row('Trending Now', 'example/trending', _trending),
            ],
          ),
        ),
        ExampleSection(
          title: 'A Menu Beside a Row',
          description:
              'The menu is its own region, so Left from any card lands on the menu '
              'item you last used, and Right goes back to the card.',
          child: WDiv(
            className: 'flex flex-row gap-6',
            children: [
              WFocusRegion(
                child: WDiv(
                  className: 'flex flex-col gap-1',
                  children: [
                    for (final String item in _menu)
                      WAnchor(
                        onTap: () {},
                        child: WDiv(
                          className: _menuItemCls,
                          child: WText(item, className: 'text-sm font-medium'),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: _row('Trending Now', 'example/menu-row', _trending),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(String title, String restoreId, List<String> titles) {
    return WDiv(
      className: 'flex flex-col gap-2',
      children: [
        WText(
          title,
          className: 'text-sm font-semibold text-slate-900 dark:text-white',
        ),
        WFocusRegion(
          restoreId: restoreId,
          child: SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              itemCount: titles.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, int index) => WAnchor(
                onTap: () {},
                child: WDiv(
                  className: _cardCls,
                  child: WText(
                    titles[index],
                    className: 'text-sm font-medium text-slate-800 dark:text-slate-100',
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
