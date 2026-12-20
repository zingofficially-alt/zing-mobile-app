import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kit.dart';

class ZNavItem {
  const ZNavItem(this.label, this.icon, {this.badge});
  final String label;
  final IconData icon;
  final String? badge;
}

/// Dark floating pill nav from the v2 files. The active tab is a brand pill
/// with its label; the others are icons only.
class ZFloatingNav extends StatelessWidget {
  const ZFloatingNav({super.key, required this.items, required this.index, required this.onTap});
  final List<ZNavItem> items;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: c.navBg,
            borderRadius: BorderRadius.circular(34),
            boxShadow: ZShadow.float(context),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < items.length; i++)
                _NavTab(
                  item: items[i],
                  active: i == index,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap(i);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({required this.item, required this.active, required this.onTap});
  final ZNavItem item;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 52,
          padding: EdgeInsets.symmetric(horizontal: active ? 18 : 14),
          decoration: BoxDecoration(
            color: active ? ZC.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(item.icon, size: 22, color: active ? Colors.white : c.navIcon),
              if (active) ...[
                const SizedBox(width: 8),
                Text(item.label, style: ZT.labelM.copyWith(color: Colors.white)),
              ],
            ]),
            if (item.badge != null)
              Positioned(left: 12, top: 0, child: ZBadge(item.badge!)),
          ]),
        ),
      ),
    );
  }
}
