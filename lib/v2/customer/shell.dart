// Customer v2 shell: the five tabs under the floating pill nav.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zing/Cart/CartProvider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/OrderProvider.dart';
import 'package:zing/Service/PresenceService.dart';

import '../kit/kit.dart';
import '../kit/nav.dart';
import 'bag.dart';
import 'common.dart';
import 'explore.dart';
import 'home.dart';
import 'orders.dart';
import 'profile.dart';

class V2CustomerShell extends StatefulWidget {
  const V2CustomerShell({super.key});
  @override
  State<V2CustomerShell> createState() => _V2CustomerShellState();
}

class _V2CustomerShellState extends State<V2CustomerShell> with WidgetsBindingObserver {
  int _index = 0;
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BagTabRequest.i.addListener(_onTabRequest);
    PresenceService.ping();
    Here.i.ensure();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    BagTabRequest.i.removeListener(_onTabRequest);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) PresenceService.ping();
  }

  void _onTabRequest() {
    final t = BagTabRequest.i.tab;
    if (t < 0) return;
    BagTabRequest.i.tab = -1;
    _select(t);
  }

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _index = i;
      _visited.add(i);
    });
  }

  static const _pages = [V2Home(), V2Explore(), V2Bag(), V2Orders(), V2Profile()];

  @override
  Widget build(BuildContext context) {
    final bag = context.watch<CartProvider>().items.length;
    final active = context.watch<OrderProvider>().orders.where((o) => o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled).length;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        extendBody: true,
        body: Stack(children: [
          for (var i = 0; i < _pages.length; i++)
            Offstage(
              offstage: _index != i,
              child: TickerMode(enabled: _index == i, child: _visited.contains(i) ? _pages[i] : const SizedBox()),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ZFloatingNav(
              index: _index,
              onTap: _select,
              items: [
                const ZNavItem('Home', LucideIcons.house),
                const ZNavItem('Explore', LucideIcons.compass),
                ZNavItem('Bag', LucideIcons.shoppingBag, badge: bag > 0 ? '$bag' : null),
                ZNavItem('Orders', LucideIcons.package, badge: active > 0 ? '$active' : null),
                const ZNavItem('Profile', LucideIcons.user),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
