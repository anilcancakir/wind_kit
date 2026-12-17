import 'package:material_ui/material_ui.dart';
import 'package:wind_kit/wind_kit.dart';

import '../../widgets/example_scaffold.dart';

class WFocusRegionBasicExamplePage extends StatefulWidget {
  const WFocusRegionBasicExamplePage({super.key});

  @override
  State<WFocusRegionBasicExamplePage> createState() =>
      _WFocusRegionBasicExamplePageState();
}

class _WFocusRegionBasicExamplePageState
    extends State<WFocusRegionBasicExamplePage> {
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

  static const String _titleCls = '''
    text-sm font-semibold
    text-slate-900 dark:text-white
  ''';

  static const String _cardTextCls = '''
    text-sm font-medium
    text-slate-800 dark:text-slate-100
  ''';

  static const String _statusCls = '''
    text-sm
    text-slate-600 dark:text-slate-400
  ''';

  /// The title the reader last activated with a click, Enter or the D-pad
  /// centre.
  String? _lastOpened;

  void _open(String title) => setState(() => _lastOpened = title);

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
              'along a row, go Down to the next row and Up again: focus returns '
              'to the card you left, not the one closest to you. Enter opens it.',
          child: WDiv(
            className: 'flex flex-col gap-6',
            children: [
              _status(),
              _row('Continue Watching', 'example/continue', _continueWatching),
              _row('Trending Now', 'example/trending', _trending),
            ],
          ),
        ),
        ExampleSection(
          title: 'A Menu Beside a Page of Rows',
          description:
              'The menu, the page body and each row are regions. Left from any '
              'card lands on the menu item you last used; Right comes back to the '
              'card you left, in whichever row it was, because the outermost '
              'region entered restores.',
          child: WDiv(
            className: 'flex flex-col gap-4',
            children: [
              _status(),
              WDiv(
                className: 'flex flex-row gap-6',
                children: [
                  WFocusRegion(
                    child: WDiv(
                      className: 'flex flex-col gap-1',
                      children: [
                        for (final String item in _menu)
                          WAnchor(
                            onTap: () => _open(item),
                            child: WDiv(
                              className: _menuItemCls,
                              child: WText(
                                item,
                                className: 'text-sm font-medium',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: WFocusRegion(
                      child: WDiv(
                        className: 'flex flex-col gap-4',
                        children: [
                          _row('Continue Watching', null, _continueWatching),
                          _row('Trending Now', null, _trending),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        ExampleSection(
          title: 'Room for the Lift',
          description:
              'Under a theme with focusScale: 1.08 a focused card grows. The '
              'reveal leaves room for the growth and the ring, so the card at '
              'either end of the row is never cut by the edge.',
          child: WindTheme(
            data: WindTheme.dataOf(context)
                .copyWith(focusScale: 1.08, syncWithSystem: false),
            child: WDiv(
              className: 'flex flex-col gap-4',
              children: [
                _status(),
                _row('Trending Now', 'example/lift', _trending),
              ],
            ),
          ),
        ),
        ExampleSection(
          title: 'Reveal Off',
          description:
              'With reveal: false the region still remembers, and scrolling is '
              'left to the traversal policy, which brings a card flush to the '
              'edge.',
          child: WDiv(
            className: 'flex flex-col gap-4',
            children: [
              _status(),
              _row(
                'Continue Watching',
                'example/no-reveal',
                _continueWatching,
                reveal: false,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _status() {
    return WText(
      _lastOpened == null ? 'Nothing opened yet' : 'Opened: $_lastOpened',
      className: _statusCls,
    );
  }

  Widget _row(
    String title,
    String? restoreId,
    List<String> titles, {
    bool reveal = true,
  }) {
    return WDiv(
      className: 'flex flex-col gap-2',
      children: [
        WText(title, className: _titleCls),
        WFocusRegion(
          restoreId: restoreId,
          reveal: reveal,
          child: SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              itemCount: titles.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, int index) => WAnchor(
                onTap: () => _open(titles[index]),
                child: WDiv(
                  className: _cardCls,
                  child: WText(titles[index], className: _cardTextCls),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
