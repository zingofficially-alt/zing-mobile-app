// Store owner v2 shell: Dashboard / Products / Orders under the floating pill
// nav (the design's segmented control).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../kit/kit.dart';
import '../kit/nav.dart';
import 'dashboard.dart';
import 'orders.dart';
import 'owner_data.dart';
import 'products.dart';

class OwnerTab extends ChangeNotifier {
  OwnerTab._();
  static final OwnerTab i = OwnerTab._();
  int index = 0;
  void go(int t) {
    index = t;
    notifyListeners();
  }
}

class V2OwnerShell extends StatelessWidget {
  const V2OwnerShell({super.key});
  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final pending = d.orders.where((o) => o.status == OrderStatus.pending).length;
    return ChangeNotifierProvider.value(
      value: OwnerTab.i,
      child: Consumer<OwnerTab>(builder: (context, t, _) {
        return PopScope(
          canPop: t.index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) t.go(0);
          },
          child: Scaffold(
            extendBody: true,
            body: Stack(children: [
              IndexedStack(index: t.index, children: const [
                V2OwnerDashboard(),
                V2OwnerProducts(),
                V2OwnerOrders(),
              ]),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ZFloatingNav(
                  index: t.index,
                  onTap: (i) {
                    HapticFeedback.selectionClick();
                    t.go(i);
                  },
                  items: [
                    const ZNavItem('Dashboard', LucideIcons.layoutDashboard),
                    const ZNavItem('Products', LucideIcons.package),
                    ZNavItem('Orders', LucideIcons.receipt, badge: pending > 0 ? '$pending' : null),
                  ],
                ),
              ),
            ]),
          ),
        );
      }),
    );
  }
}

/// Small header row used at the top of the owner tabs.
class OwnerHeader extends StatelessWidget {
  const OwnerHeader({super.key, this.over = 'Store management', this.title = 'My store', this.actions = const []});
  final String over, title;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Row(children: [
        ZCircle(LucideIcons.chevronLeft, glass: true, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(over.toUpperCase(), style: ZT.overline.copyWith(color: c.heroTextMuted)),
            Text(title, style: ZT.titleS.copyWith(color: ZC.heroText)),
          ]),
        ),
        for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 10), actions[i]],
      ]),
    );
  }
}
