// Admin v2 shell: Overview / Users / Stores / Orders / More under the
// floating pill nav. Only admins get in.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zing/Service/CoustomUserProvider.dart';

import '../customer/inbox.dart';
import '../kit/kit.dart';
import '../kit/nav.dart';
import '../routes.dart';
import 'admin_data.dart';
import 'more.dart';
import 'orders.dart';
import 'overview.dart';
import 'stores.dart';
import 'users.dart';

class AdminTab extends ChangeNotifier {
  AdminTab._();
  static final AdminTab i = AdminTab._();
  int index = 0;
  void go(int t) {
    index = t;
    notifyListeners();
  }
}

class V2AdminShell extends StatefulWidget {
  const V2AdminShell({super.key});
  @override
  State<V2AdminShell> createState() => _V2AdminShellState();
}

class _V2AdminShellState extends State<V2AdminShell> {
  @override
  void initState() {
    super.initState();
    AdminTab.i.index = 0;
    AdminData.i.load();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<CustomUserProvider>().user;
    if (me != null && !me.isAdmin) {
      return ZPlainScaffold(
        child: Column(children: [
          const ZTopBar(),
          ZEmpty(
            icon: LucideIcons.shieldOff,
            title: 'Admins only',
            body: 'This area is for the ZING team.',
            button: 'Back to shopping',
            onButton: () => Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false),
          ),
        ]),
      );
    }
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: AdminData.i),
        ChangeNotifierProvider.value(value: AdminTab.i),
      ],
      child: Consumer2<AdminTab, AdminData>(builder: (context, t, d, _) {
        return PopScope(
          canPop: t.index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) t.go(0);
          },
          child: Scaffold(
            extendBody: true,
            body: Stack(children: [
              IndexedStack(index: t.index, children: const [
                V2AdminOverview(),
                V2AdminUsers(),
                V2AdminStores(),
                V2AdminOrders(),
                V2AdminMore(),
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
                    const ZNavItem('Overview', LucideIcons.layoutDashboard),
                    ZNavItem('Users', LucideIcons.users, badge: d.requests.isEmpty ? null : '${d.requests.length}'),
                    const ZNavItem('Stores', LucideIcons.store),
                    const ZNavItem('Orders', LucideIcons.receipt),
                    const ZNavItem('More', LucideIcons.ellipsis),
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

/// "ZING ADMIN / name" header with shopping and notification buttons.
class AdminHeader extends StatelessWidget {
  const AdminHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final me = context.watch<CustomUserProvider>().user;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Row(children: [
        const ZLogo(size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ZING ADMIN', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            Text(me?.name ?? 'Admin', style: ZT.titleS.copyWith(color: ZC.heroText)),
          ]),
        ),
        ZCircle(LucideIcons.shoppingBag,
            glass: true,
            tooltip: 'Back to shopping',
            onTap: () => Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false)),
        const SizedBox(width: 10),
        ZCircle(LucideIcons.bell,
            glass: true,
            tooltip: 'Notifications',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2Notifications()))),
      ]),
    );
  }
}

/// Big page title block used by the admin tabs ("PEOPLE / Users ...").
class AdminTitle extends StatelessWidget {
  const AdminTitle({super.key, required this.over, required this.title, this.sub});
  final String over, title;
  final String? sub;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(over.toUpperCase(), style: ZT.overline.copyWith(color: c.heroTextMuted)),
        const SizedBox(height: 6),
        Text(title, style: ZT.displayL.copyWith(color: ZC.heroText)),
        if (sub != null) ...[
          const SizedBox(height: 4),
          Text(sub!, style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
        ],
      ]),
    );
  }
}

/// Frosted search field on the hero.
class GlassSearch extends StatelessWidget {
  const GlassSearch({super.key, required this.hint, required this.onChanged, this.onFilter, this.controller});
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback? onFilter;
  final TextEditingController? controller;
  @override
  Widget build(BuildContext context) => Container(
        height: 50,
        padding: const EdgeInsets.only(left: 14, right: 5),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
        child: Row(children: [
          const Icon(LucideIcons.search, size: 18, color: Color(0xFF5C5C70)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: ZT.bodyM.copyWith(color: const Color(0xFF0D0D15)),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: hint,
                hintStyle: ZT.bodyM.copyWith(color: const Color(0xFF9696AA)),
              ),
            ),
          ),
          if (onFilter != null)
            ZCircle(LucideIcons.slidersHorizontal, size: 40, iconSize: 17, bg: ZC.primary, color: Colors.white, onTap: onFilter),
        ]),
      );
}

String ago(DateTime? d) {
  if (d == null) return '\u2014';
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 24 * 60) return '${m ~/ 60} h ago';
  if (m < 7 * 24 * 60) return '${m ~/ (24 * 60)} days ago';
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${mo[d.month - 1]}';
}

String monthYear(DateTime? d) {
  if (d == null) return '\u2014';
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${mo[d.month - 1]} ${d.year}';
}

String dayMonthYear(DateTime? d) {
  if (d == null) return '\u2014';
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${mo[d.month - 1]} ${d.year}';
}
