import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'frosted_surface.dart';
import 'text_overflows.dart';

class VavakaTab {
  const VavakaTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

const vavakaTabs = [
  VavakaTab('Vavaka', Icons.menu_book_outlined),
  VavakaTab('Tiana', Icons.star_border),
  VavakaTab('Vao haingana', Icons.schedule),
  VavakaTab('Tsiahy', Icons.notifications_none),
];

const _tabBarRadius = BorderRadius.all(Radius.circular(39));
const _tabPadding = 6.0;
const _tabHighlightRadius = BorderRadius.all(Radius.circular(27));

/// Floating pill tab bar from the Figma "TabBar" component.
class VavakaTabBar extends StatelessWidget {
  const VavakaTabBar({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.inPane = false,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// In the split-view master pane the pill sits on the pane surface instead.
  final bool inPane;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final tint = inPane ? colors.background : colors.surface;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        child: FrostedSurface(
          tint: tint,
          // Solid enough that list text passing behind keeps labels readable.
          tintOpacity: 0.90,
          borderRadius: _tabBarRadius,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedAlign(
                      alignment: AlignmentDirectional(
                        2 * currentIndex / (vavakaTabs.length - 1) - 1,
                        0,
                      ),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeInOutCubic,
                      child: FractionallySizedBox(
                        widthFactor: 1 / vavakaTabs.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.tabSelectedBackground,
                            borderRadius: _tabHighlightRadius,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var index = 0; index < vavakaTabs.length; index++)
                      Expanded(
                        child: _TabButton(
                          tab: vavakaTabs[index],
                          selected: index == currentIndex,
                          onTap: () => onSelected(index),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final VavakaTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    // textMuted is too faint for 10–11 pt labels (WCAG AA wants 4.5:1).
    final color = selected ? colors.tabSelected : colors.textSecondary;
    final labelStyle = TextStyle(
      // 10 pt fits every label on phones; desktop has room for more.
      fontSize: isDesktop ? 11 : 10,
      letterSpacing: 0.1,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      color: color,
    );
    final button = Semantics(
      selected: selected,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: _tabHighlightRadius,
          child: Padding(
            padding: const EdgeInsets.all(_tabPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  tab.icon,
                  size: navigationIconSize(context, 22),
                  color: color,
                ),
                const SizedBox(height: 4),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labelStyle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // A label cut off at a large text size shows in full in a tooltip, on
    // hover or long-press anywhere on the tab.
    return LayoutBuilder(
      builder: (context, constraints) =>
          textOverflows(
            context,
            tab.label,
            labelStyle,
            maxWidth: max(0, constraints.maxWidth - 2 * _tabPadding),
          )
          ? Tooltip(
              message: tab.label,
              // Above the tab, clear of the finger and the home indicator.
              preferBelow: false,
              excludeFromSemantics: true,
              child: button,
            )
          : button,
    );
  }
}
