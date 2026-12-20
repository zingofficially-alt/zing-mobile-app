// Admin v2 · Overview: headline, key numbers, needs attention, this month,
// new sign-ups chart, orders by status, orders per day, quick actions and
// recent activity; plus the loading and error states.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/common.dart';
import '../kit/kit.dart';
import 'admin_data.dart';
import 'more.dart';
import 'receipts.dart';
import 'shell.dart';
import 'users.dart';

class V2AdminOverview extends StatefulWidget {
  const V2AdminOverview({super.key});
  @override
  State<V2AdminOverview> createState() => _V2AdminOverviewState();
}

class _V2AdminOverviewState extends State<V2AdminOverview> {
  int _days = 7;

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final c = ZC.of(context);
    final now = DateTime.now();
    const days = ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'];
    const months = ['JANUARY', 'FEBRUARY', 'MARCH', 'APRIL', 'MAY', 'JUNE', 'JULY', 'AUGUST', 'SEPTEMBER', 'OCTOBER', 'NOVEMBER', 'DECEMBER'];
    final dateLine = '${days[now.weekday - 1]} \u00b7 ${now.day} ${months[now.month - 1]}';

    if (d.loading && d.users.isEmpty) {
      return ZHeroScaffold(
        hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const AdminHeader(),
          AdminTitle(over: dateLine, title: 'Getting today ready\u2026'),
          const Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 40), child: ZSkeleton(height: 72, radius: 24)),
        ]),
        body: [
          for (var i = 0; i < 5; i++)
            const Padding(padding: EdgeInsets.fromLTRB(20, 16, 20, 0), child: ZSkeleton(height: 80, radius: 24)),
        ],
      );
    }
    if (d.error != null && d.users.isEmpty) {
      return ZHeroScaffold(
        hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const AdminHeader(),
          AdminTitle(over: dateLine, title: 'Overview'),
          const SizedBox(height: 36),
        ]),
        body: [
          ZEmpty(
            icon: LucideIcons.wifiOff,
            title: 'Couldn\u2019t load the overview',
            body: 'Check your connection and try again. Your data is safe.',
            button: 'Try again',
            buttonIcon: LucideIcons.refreshCw,
            onButton: d.load,
          ),
        ],
      );
    }

    final requests = d.requests;
    final expired = d.stores.where((s) => d.storeState(s) == 'expired').length;
    final pending = d.pendingOld.length;
    final things = [requests.isNotEmpty, expired > 0, pending > 0].where((x) => x).length;
    const words = ['Nothing needs you', 'One thing needs you', 'Two things need you', 'Three things need you'];
    final live = d.stores.where((s) => d.storeState(s) == 'live').length;
    final ordersToday = d.orders.where((o) => DateUtils.isSameDay(o.placedAt.toDate(), now)).length;
    final monthStart = DateTime(now.year, now.month);
    int newSince(Iterable<DateTime?> xs) => xs.where((x) => x != null && x.isAfter(monthStart)).length;

    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AdminHeader(),
        AdminTitle(
          over: dateLine,
          title: '${words[things]} today',
          sub: things == 0
              ? 'All requests handled and every store is up to date.'
              : '${requests.length} owner requests, $expired expired stores and $pending pending orders.',
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(children: [
            for (final (v, k) in [
              (compactCount(d.users.length), 'Users'),
              ('$live', 'Live stores'),
              ('$ordersToday', 'Orders today'),
            ])
              Expanded(
                child: Column(children: [
                  Text(v, style: ZT.titleL.copyWith(color: ZC.heroText)),
                  Text(k, style: ZT.caption.copyWith(color: c.heroTextMuted)),
                ]),
              ),
          ]),
        ),
      ]),
      body: [
        ZSection('Needs attention', sub: 'Sorted by urgency', action: 'All', onAction: () => AdminTab.i.go(1), top: 16),
        ZGroup([
          _attn(context, LucideIcons.userPlus, ZTone.warning, 'Owner requests',
              requests.isEmpty ? 'No new requests' : '${requests.take(2).map((u) => u.name.split(' ').first).join(' and ')} want to sell on ZING',
              requests.length, () => AdminTab.i.go(1)),
          _attn(context, LucideIcons.fileText, ZTone.warning, 'Payment receipts',
              d.pendingReceipts.isEmpty ? 'No receipts to check' : 'Approve to turn stores back on',
              d.pendingReceipts.length,
              () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChangeNotifierProvider.value(value: d, child: const V2AdminReceipts())))),
          _attn(context, LucideIcons.calendarX, ZTone.error, 'Expired subscriptions',
              'Hidden from shoppers until they renew', expired, () => AdminTab.i.go(2)),
          _attn(context, LucideIcons.hourglass, ZTone.info, 'Pending for 24h+',
              'Orders stores have not processed yet', pending, () => AdminTab.i.go(3)),
        ]),
        ZSection('This month', sub: '1\u2013${now.day} ${months[now.month - 1][0]}${months[now.month - 1].substring(1, 3).toLowerCase()}'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            Row(children: [
              _metric(context, LucideIcons.users, ZTone.brand, compactCount(d.users.length), 'Users',
                  '+${newSince(d.users.map((u) => d.joined[u.id]))} new', () => AdminTab.i.go(1)),
              const SizedBox(width: 12),
              _metric(context, LucideIcons.store, ZTone.info, '${d.users.where((u) => u.isOwner).length}', 'Store owners',
                  '+${newSince(d.users.where((u) => u.isOwner).map((u) => d.joined[u.id]))} new', () => AdminTab.i.go(1)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _metric(context, LucideIcons.store, ZTone.success, '$live', 'Live stores', null, () => AdminTab.i.go(2)),
              const SizedBox(width: 12),
              _metric(context, LucideIcons.shieldCheck, ZTone.error, '${d.users.where((u) => u.isAdmin).length}', 'Admins',
                  null, () => AdminTab.i.go(1)),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        _SignUps(d: d),
        const SizedBox(height: 12),
        _ByStatus(d: d, days: _days, onDays: (v) => setState(() => _days = v)),
        const SizedBox(height: 12),
        _PerDay(d: d),
        const ZSection('Quick actions'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            Row(children: [
              _quick(context, LucideIcons.userPlus, ZTone.brand, 'Add account', 'Admin, owner or user',
                  () => _push(const V2AddAccount())),
              const SizedBox(width: 12),
              _quick(context, LucideIcons.badgePercent, ZTone.error, 'New offer', 'Home banner',
                  () => _push(const V2OfferEditor())),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _quick(context, LucideIcons.megaphone, ZTone.info, 'New ad', 'Image and text', () => _push(const V2AdEditor())),
              const SizedBox(width: 12),
              _quick(context, LucideIcons.banknote, ZTone.success, 'Registration fee', '${rs(d.fee)} now',
                  () => _push(const V2RegistrationFee())),
            ]),
          ]),
        ),
        const ZSection('Recent activity', sub: 'From account, store and order dates'),
        _Recent(d: d),
      ],
    );
  }

  Widget _attn(BuildContext context, IconData i, ZTone t, String title, String sub, int n, VoidCallback onTap) {
    final (fg, bg) = ZPill.colors(context, t);
    return ZRow(i, title,
        sub: sub,
        tile: bg,
        iconColor: fg,
        onTap: onTap,
        trailing: Row(children: [
          Container(
            constraints: const BoxConstraints(minWidth: 26),
            height: 26,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
            child: Text('$n', style: ZT.labelS.copyWith(color: fg)),
          ),
          const SizedBox(width: 6),
          Icon(LucideIcons.chevronRight, size: 18, color: ZC.of(context).text3),
        ]));
  }

  Widget _metric(BuildContext context, IconData i, ZTone t, String v, String k, String? delta, VoidCallback onTap) {
    final c = ZC.of(context);
    final (fg, bg) = ZPill.colors(context, t);
    return Expanded(
      child: ZCard(
        padding: const EdgeInsets.all(16),
        radius: 24,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            ZIconTile(i, bg: bg, fg: fg),
            const Spacer(),
            Icon(LucideIcons.arrowUpRight, size: 16, color: c.text3),
          ]),
          const SizedBox(height: 18),
          Text(v, style: ZT.titleL.copyWith(color: c.text)),
          Text(k, style: ZT.bodyS.copyWith(color: c.text2)),
          const SizedBox(height: 8),
          ZPill(delta ?? 'No change', tone: delta == null || delta.startsWith('+0') ? ZTone.neutral : ZTone.success, dot: false),
        ]),
      ),
    );
  }

  Widget _quick(BuildContext context, IconData i, ZTone t, String title, String sub, VoidCallback onTap) {
    final c = ZC.of(context);
    final (fg, bg) = ZPill.colors(context, t);
    return Expanded(
      child: ZCard(
        padding: const EdgeInsets.all(16),
        radius: 24,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ZIconTile(i, bg: bg, fg: fg),
          const SizedBox(height: 16),
          Text(title, style: ZT.labelL.copyWith(color: c.text)),
          Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
        ]),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.sub, required this.child, this.right});
  final String title, sub;
  final Widget child;
  final Widget? right;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ZCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZT.titleS.copyWith(color: c.text)),
              Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
          if (right != null) right!,
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}

Widget _delta(int now, int before, String label) {
  if (before == 0) return const SizedBox();
  final p = ((now - before) / before * 100).round();
  return ZPill('${p >= 0 ? '+' : ''}$p% $label', tone: p >= 0 ? ZTone.success : ZTone.error, dot: false);
}

class _SignUps extends StatelessWidget {
  const _SignUps({required this.d});
  final AdminData d;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final now = DateTime.now();
    const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final months = [for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i)];
    int count(DateTime m, bool owners) => d.users
        .where((u) => !owners || u.isOwner)
        .where((u) {
          final j = d.joined[u.id];
          return j != null && j.year == m.year && j.month == m.month;
        })
        .length;
    final users = months.map((m) => count(m, false)).toList();
    final stores = months.map((m) => count(m, true)).toList();
    final maxV = users.fold<int>(1, (a, b) => a > b ? a : b);
    return _ChartCard(
      title: 'New sign-ups',
      sub: 'Accounts and store owners per month',
      right: const ZChip('6 months', height: 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${users.last}', style: ZT.titleL.copyWith(color: c.text)),
          const SizedBox(width: 8),
          _delta(users.last, users[4], 'vs ${mo[months[4].month - 1]}'),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 120,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    height: 10 + 80 * users[i] / maxV,
                    decoration: BoxDecoration(
                      color: i == 5 ? ZC.primary : ZC.primaryLight.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                      border: Border(top: BorderSide(color: ZC.accent, width: 4.0 * (stores[i] > 0 ? 1 : 0))),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(mo[months[i].month - 1],
                      style: ZT.caption.copyWith(color: i == 5 ? c.text : c.text3)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          _legend(context, ZC.primary, 'Users'),
          const SizedBox(width: 14),
          _legend(context, ZC.accent, 'Store owners'),
        ]),
      ]),
    );
  }
}

Widget _legend(BuildContext context, Color col, String t) => Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text(t, style: ZT.caption.copyWith(color: ZC.of(context).text2)),
    ]);

class _ByStatus extends StatelessWidget {
  const _ByStatus({required this.d, required this.days, required this.onDays});
  final AdminData d;
  final int days;
  final ValueChanged<int> onDays;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final since = DateTime.now().subtract(Duration(days: days));
    final list = d.orders.where((o) => o.placedAt.toDate().isAfter(since)).toList();
    final colors = {
      OrderStatus.delivered: c.success,
      OrderStatus.shipped: ZC.primary,
      OrderStatus.processed: ZC.primaryLight,
      OrderStatus.pending: c.warning,
      OrderStatus.cancelled: c.error,
    };
    final counts = {for (final s in colors.keys) s: list.where((o) => o.status == s).length};
    final value = list.where((o) => o.status != OrderStatus.cancelled).fold<double>(0, (a, o) => a + o.totalPrice);
    return _ChartCard(
      title: 'Orders by status',
      sub: 'Last $days days \u00b7 ${list.length} orders',
      right: ZChip('$days days', icon: LucideIcons.chevronDown, height: 32, onTap: () => onDays(days == 7 ? 30 : 7)),
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 10,
            child: Row(children: [
              if (list.isEmpty) Expanded(child: Container(color: c.surface2)),
              for (final e in counts.entries)
                if (e.value > 0) Expanded(flex: e.value, child: Container(color: colors[e.key], margin: const EdgeInsets.only(right: 3))),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        for (final e in counts.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: colors[e.key], shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(child: Text(e.key, style: ZT.bodyM.copyWith(color: c.text2))),
              Text('${e.value}', style: ZT.labelL.copyWith(color: c.text)),
            ]),
          ),
        const SizedBox(height: 6),
        ZDivider(),
        const SizedBox(height: 10),
        Row(children: [
          Text('Order value', style: ZT.labelL.copyWith(color: c.text)),
          const Spacer(),
          Text(rs(value), style: ZT.priceM.copyWith(color: c.text)),
        ]),
      ]),
    );
  }
}

class _PerDay extends StatelessWidget {
  const _PerDay({required this.d});
  final AdminData d;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final lastMonday = monday.subtract(const Duration(days: 7));
    final per = List<int>.filled(7, 0);
    var last = 0;
    for (final o in d.orders) {
      final t = o.placedAt.toDate();
      if (!t.isBefore(monday)) {
        final i = t.difference(monday).inDays;
        if (i < 7) per[i]++;
      } else if (!t.isBefore(lastMonday)) {
        last++;
      }
    }
    final total = per.fold<int>(0, (a, b) => a + b);
    final maxV = per.fold<int>(1, (a, b) => a > b ? a : b);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return _ChartCard(
      title: 'Orders per day',
      sub: 'Placed this week',
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('$total', style: ZT.titleL.copyWith(color: c.text)),
          const SizedBox(width: 8),
          _delta(total, last, 'vs last week'),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 110,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    height: 8 + 76 * per[i] / maxV,
                    decoration: BoxDecoration(
                        color: i > now.weekday - 1 ? c.surface2 : ZC.primary, borderRadius: BorderRadius.circular(8)),
                  ),
                  const SizedBox(height: 6),
                  Text(days[i], style: ZT.caption.copyWith(color: i == now.weekday - 1 ? c.text : c.text3)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.d});
  final AdminData d;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final items = <(DateTime, IconData, ZTone, String)>[];
    for (final u in d.users.take(30)) {
      final j = d.joined[u.id];
      if (j != null) items.add((j, LucideIcons.userPlus, ZTone.brand, '${u.name.isEmpty ? u.email : u.name} created an account'));
    }
    for (final e in d.lastPayment.entries) {
      final s = d.storeOf(e.key);
      if (s != null) {
        items.add((e.value.paymentDate.toDate(), LucideIcons.store, ZTone.success, '${s.name} renewed its subscription'));
      }
    }
    for (final o in d.orders.take(30)) {
      for (final h in o.statusHistory) {
        if (h.status == OrderStatus.pending) continue;
        items.add((h.at.toDate(), LucideIcons.receipt, h.status == OrderStatus.cancelled ? ZTone.error : ZTone.info,
            'Order ${orderCode(o.id)} marked ${h.status} by ${o.storeName}'));
      }
    }
    items.sort((a, b) => b.$1.compareTo(a.$1));
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('Nothing yet.', style: ZT.bodyM.copyWith(color: c.text2)),
      );
    }
    return ZCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(children: [
        for (final it in items.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Builder(builder: (context) {
                final (fg, bg) = ZPill.colors(context, it.$3);
                return ZIconTile(it.$2, bg: bg, fg: fg, size: 34, iconSize: 16, radius: 11);
              }),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.$4, style: ZT.labelM.copyWith(color: c.text)),
                  Text(ago(it.$1), style: ZT.caption.copyWith(color: c.text3)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}
