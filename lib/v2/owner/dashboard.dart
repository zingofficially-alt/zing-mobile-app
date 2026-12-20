// Store owner v2 · Dashboard: store card, subscription status, sales this
// week, store overview, needs attention, quick actions, recent orders and
// recent activity.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/common.dart';
import '../customer/inbox.dart';
import '../kit/kit.dart';
import '../routes.dart';
import 'access.dart';
import 'chats.dart';
import 'orders.dart';
import 'owner_data.dart';
import 'products.dart';
import 'shell.dart';
import 'store_form.dart';

class V2OwnerDashboard extends StatefulWidget {
  const V2OwnerDashboard({super.key});
  @override
  State<V2OwnerDashboard> createState() => _V2OwnerDashboardState();
}

class _V2OwnerDashboardState extends State<V2OwnerDashboard> {
  bool _more = false;

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _menu(OwnerData d) => showZSheet(context,
      title: d.store?.name,
      builder: (ctx) => ZGroup([
            ZRow(LucideIcons.pencil, 'Edit store', onTap: () {
              Navigator.pop(ctx);
              _push(V2StoreForm(store: d.store));
            }),
            ZRow(LucideIcons.messageCircle, 'Customer chats', onTap: () {
              Navigator.pop(ctx);
              _push(const V2OwnerChats());
            }),
            ZRow(LucideIcons.refreshCw, 'Renew access', onTap: () {
              Navigator.pop(ctx);
              _push(const V2RenewAccess());
            }),
            ZRow(LucideIcons.shoppingBag, 'Back to shopping', onTap: () {
              Navigator.pop(ctx);
              Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
            }),
          ], margin: EdgeInsets.zero));

  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final s = d.store!;
    final c = ZC.of(context);
    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        OwnerHeader(actions: [
          ZCircle(LucideIcons.bell, glass: true, tooltip: 'Notifications', onTap: () => _push(const V2Notifications())),
          ZCircle(LucideIcons.ellipsis, glass: true, tooltip: 'More', onTap: () => _menu(d)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Row(children: [
            Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Text(initials(s.name), style: ZT.titleM.copyWith(color: ZC.primary)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: ZT.titleL.copyWith(color: ZC.heroText), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Row(children: [
                  ZChip(s.category, icon: categoryIcon(s.category), glass: true, height: 28),
                  const SizedBox(width: 6),
                  ZPill(s.isActive ? 'Live' : 'Hidden', tone: s.isActive ? ZTone.success : ZTone.error, solidBg: true),
                ]),
              ]),
            ),
          ]),
        ),
        _StoreInfo(store: s, more: _more, onMore: () => setState(() => _more = !_more)),
      ]),
      body: [
        const SizedBox(height: 16),
        _AccessCard(d: d),
        const ZSection('Sales this week', sub: 'Monday to Sunday', top: 24),
        _SalesCard(week: d.week),
        const ZSection('Store overview', sub: 'All time \u00b7 cancelled orders not counted'),
        _Overview(d: d, push: _push),
        const ZSection('Needs attention'),
        _Attention(d: d, push: _push),
        const ZSection('Quick actions'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            _Quick(LucideIcons.packagePlus, 'Add product', primary: true, onTap: () => _push(const V2ProductForm())),
            _Quick(LucideIcons.pencil, 'Edit store', onTap: () => _push(V2StoreForm(store: s))),
            _Quick(LucideIcons.messageCircle, 'Customer chat', onTap: () => _push(const V2OwnerChats())),
            _Quick(LucideIcons.chartColumn, 'View analytics', onTap: () => OwnerTab.i.go(2)),
          ]),
        ),
        ZSection('Recent orders', sub: 'Newest first', action: 'See all', onAction: () => OwnerTab.i.go(2)),
        if (d.orders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('No orders yet. They\u2019ll show up here.', style: ZT.bodyM.copyWith(color: c.text2)),
          )
        else
          for (final o in d.orders.take(3)) OwnerOrderCard(o),
        const ZSection('Recent activity'),
        _Activity(d: d),
      ],
    );
  }
}

class _StoreInfo extends StatelessWidget {
  const _StoreInfo({required this.store, required this.more, required this.onMore});
  final Store store;
  final bool more;
  final VoidCallback onMore;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget row(IconData i, String k, String v, String action, IconData ai, VoidCallback onTap) => Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(i, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k, style: ZT.caption.copyWith(color: c.heroTextMuted)),
              Text(v, style: ZT.labelL.copyWith(color: ZC.heroText), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          ZTap(
            onTap: onTap,
            child: Row(children: [
              Text(action, style: ZT.labelM.copyWith(color: ZC.heroText)),
              const SizedBox(width: 4),
              Icon(ai, size: 14, color: ZC.heroText),
            ]),
          ),
        ]);
    final hours = store.openStatus();
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(children: [
        row(LucideIcons.phone, 'Contact \u00b7 tap to copy', store.phoneNumber, 'Copy', LucideIcons.copy, () {
          Clipboard.setData(ClipboardData(text: store.phoneNumber));
          zToast(context, 'Phone number copied');
        }),
        Divider(color: Colors.white.withValues(alpha: 0.15), height: 24),
        row(LucideIcons.mapPin, 'Store location',
            '${store.location.latitude.toStringAsFixed(4)}, ${store.location.longitude.toStringAsFixed(4)}', 'Map',
            LucideIcons.arrowUpRight, () {
          launchUrl(
              Uri.parse(
                  'https://www.google.com/maps/search/?api=1&query=${store.location.latitude},${store.location.longitude}'),
              mode: LaunchMode.externalApplication);
        }),
        if (more) ...[
          Divider(color: Colors.white.withValues(alpha: 0.15), height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(store.description.isEmpty ? 'No description yet.' : store.description,
                style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Icon(LucideIcons.truck, size: 14, color: c.heroTextMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                  (store.deliveryOptions ?? []).isEmpty ? 'No delivery options' : store.deliveryOptions!.join(' \u00b7 '),
                  style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
            ),
          ]),
          if (hours != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(LucideIcons.clock, size: 14, color: c.heroTextMuted),
              const SizedBox(width: 6),
              Text(hours.label, style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
            ]),
          ],
        ],
        const SizedBox(height: 10),
        ZTap(
          onTap: onMore,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(more ? 'Show less' : 'Show more details', style: ZT.labelM.copyWith(color: ZC.heroText)),
            const SizedBox(width: 4),
            Icon(more ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 14, color: ZC.heroText),
          ]),
        ),
      ]),
    );
  }
}

class _AccessCard extends StatelessWidget {
  const _AccessCard({required this.d});
  final OwnerData d;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final left = d.daysLeft;
    final hidden = !(d.store?.isActive ?? true) || (left != null && left <= 0);
    final ending = !hidden && left != null && left <= 5;
    final tone = hidden ? ZTone.error : (ending ? ZTone.warning : ZTone.success);
    final (fg, bg) = ZPill.colors(context, tone);
    final title = hidden ? 'Subscription ended' : (ending ? 'Subscription ending soon' : 'Your store is live');
    final sub = hidden
        ? 'Your store is hidden from customers.'
        : (left == null ? 'Access approved' : '$left days of access left${ending ? '. Renew to stay visible.' : ''}');
    void renew() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2RenewAccess()));
    return ZCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      border: tone == ZTone.success ? null : fg,
      child: Column(children: [
        Row(children: [
          ZIconTile(hidden ? LucideIcons.circleX : (ending ? LucideIcons.triangleAlert : LucideIcons.shieldCheck),
              bg: bg, fg: fg, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZT.titleS.copyWith(color: hidden ? c.error : (ending ? c.warning : c.text))),
              Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
          ZButton('Renew',
              small: true,
              expand: false,
              icon: LucideIcons.refreshCw,
              kind: tone == ZTone.success ? ZBtnKind.soft : (hidden ? ZBtnKind.danger : ZBtnKind.primary),
              onPressed: renew),
        ]),
        if (left != null && !hidden) ...[
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (left / CustomUser.accessDays).clamp(0, 1).toDouble(),
              minHeight: 6,
              backgroundColor: c.surface2,
              color: fg,
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Text('Paid ${shortDate(d.lastPaidAt!, time: false)}', style: ZT.caption.copyWith(color: c.text3)),
            const Spacer(),
            Text('Access ends ${shortDate(d.accessEnds!, time: false)}', style: ZT.caption.copyWith(color: c.text3)),
          ]),
        ],
      ]),
    );
  }
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.week});
  final List<double> week;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final total = week.fold<double>(0, (a, b) => a + b);
    final max = week.reduce((a, b) => a > b ? a : b);
    final best = total == 0 ? -1 : week.indexOf(max);
    final today = DateTime.now().weekday - 1;
    return ZCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rs(total), style: ZT.displayL.copyWith(color: c.text, fontSize: 30)),
              Text('Revenue this week', style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
          if (best >= 0) ZPill('Best day \u00b7 ${days[best].substring(0, 3)}', tone: ZTone.brand, dot: false),
        ]),
        const SizedBox(height: 20),
        SizedBox(
          height: 156, // tallest bar + label + best-day tag
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (i == best)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(color: c.inverse, borderRadius: BorderRadius.circular(8)),
                      child: Text('Rs ${compactCount(week[i].round())}',
                          style: ZT.micro.copyWith(color: c.textInverse)),
                    ),
                  Container(
                    height: max == 0 ? 16 : 16 + 84 * (week[i] / max),
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: i == best ? ZC.primary : (i > today ? c.surface2 : c.primarySoft),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(days[i],
                      style: ZT.caption.copyWith(color: i == best ? c.textBrand : c.text3)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.d, required this.push});
  final OwnerData d;
  final void Function(Widget) push;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget tile(IconData i, String v, String k, VoidCallback onTap, {bool brand = false, ZTone tone = ZTone.brand}) {
      final (fg, bg) = ZPill.colors(context, tone);
      return Expanded(
        child: ZCard(
          color: brand ? ZC.primary : null,
          padding: const EdgeInsets.all(16),
          radius: 24,
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ZIconTile(i, bg: brand ? Colors.white.withValues(alpha: 0.18) : bg, fg: brand ? Colors.white : fg),
              const Spacer(),
              Icon(LucideIcons.arrowUpRight, size: 16, color: brand ? Colors.white70 : c.text3),
            ]),
            const SizedBox(height: 22),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(v, style: ZT.titleL.copyWith(color: brand ? Colors.white : c.text)),
            ),
            Text(k, style: ZT.bodyS.copyWith(color: brand ? Colors.white70 : c.text2)),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(children: [
        Row(children: [
          tile(LucideIcons.wallet, rs(d.revenue), 'Revenue', () => OwnerTab.i.go(2), brand: true),
          const SizedBox(width: 12),
          tile(LucideIcons.receipt, '${d.liveOrders.length}', 'Orders', () => OwnerTab.i.go(2), tone: ZTone.info),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          tile(LucideIcons.package, '${d.products.length}', 'Products', () => OwnerTab.i.go(1)),
          const SizedBox(width: 12),
          tile(LucideIcons.users, '${d.customers}', 'Customers', () => push(const V2OwnerChats()), tone: ZTone.success),
        ]),
      ]),
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({required this.d, required this.push});
  final OwnerData d;
  final void Function(Widget) push;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final pending = d.orders.where((o) => o.status == OrderStatus.pending).length;
    final out = d.products.where((p) => !p.inStock).toList();
    final low = d.products.where((p) => p.lowStock).toList();
    final todayChats = d.chats.where((ch) => DateUtils.isSameDay(ch.at, DateTime.now())).toList();
    Widget item(IconData i, ZTone t, String title, String sub, VoidCallback onTap, {int? badge}) {
      final (fg, bg) = ZPill.colors(context, t);
      return ZRow(i, title,
          sub: sub,
          tile: bg,
          iconColor: fg,
          onTap: onTap,
          trailing: badge == null
              ? null
              : Row(children: [
                  ZBadge('$badge', color: fg),
                  const SizedBox(width: 6),
                  Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
                ]));
    }

    final rows = <Widget>[
      if (pending > 0)
        item(LucideIcons.bellRing, ZTone.warning, '$pending new order${pending == 1 ? '' : 's'}',
            'Waiting for you to process', () => OwnerTab.i.go(2), badge: pending),
      if (out.isNotEmpty)
        item(LucideIcons.packageX, ZTone.error, '${out.length} product${out.length == 1 ? '' : 's'} out of stock',
            out.map((p) => p.name).take(2).join(', '), () => OwnerTab.i.go(1)),
      if (low.isNotEmpty)
        item(LucideIcons.triangleAlert, ZTone.warning, '${low.length} product${low.length == 1 ? '' : 's'} low on stock',
            low.map((p) => '${p.name} \u00b7 ${p.quantity} left').take(2).join(', '), () => OwnerTab.i.go(1)),
      if (todayChats.isNotEmpty)
        item(LucideIcons.messageCircle, ZTone.info, '${todayChats.length} chat${todayChats.length == 1 ? '' : 's'} today',
            todayChats.map((ch) => ch.customer?.name ?? 'Customer').take(2).join(', '),
            () => push(const V2OwnerChats()),
            badge: todayChats.length),
    ];
    if (rows.isEmpty) {
      return ZGroup([
        ZRow(LucideIcons.circleCheck, 'All caught up',
            sub: 'No new orders or stock problems', tile: c.successSoft, iconColor: c.success, chevron: false),
      ]);
    }
    return ZGroup(rows);
  }
}

class _Quick extends StatelessWidget {
  const _Quick(this.icon, this.label, {this.primary = false, required this.onTap});
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ZCard(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          radius: 22,
          onTap: onTap,
          child: Column(children: [
            ZIconTile(icon, bg: primary ? ZC.primary : c.primarySoft, fg: primary ? Colors.white : c.textBrand),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center, maxLines: 2, style: ZT.labelS.copyWith(color: c.text)),
          ]),
        ),
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.d});
  final OwnerData d;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final items = <(DateTime, IconData, ZTone, String)>[];
    for (final o in d.orders.take(20)) {
      final who = o.userDetails?.name ?? 'a customer';
      items.add((o.placedAt.toDate(), LucideIcons.receipt, ZTone.warning, 'New order ${orderCode(o.id)} from $who'));
      for (final h in o.statusHistory) {
        if (h.status == OrderStatus.pending) continue;
        final tone = h.status == OrderStatus.cancelled
            ? ZTone.error
            : (h.status == OrderStatus.delivered ? ZTone.success : ZTone.brand);
        items.add((h.at.toDate(), LucideIcons.package, tone, 'Order ${orderCode(o.id)} marked ${h.status}'));
      }
    }
    for (final p in d.products.where((p) => p.lowStock).take(3)) {
      items.add((DateTime.now(), LucideIcons.triangleAlert, ZTone.warning, '${p.name} is low on stock (${p.quantity} left)'));
    }
    items.sort((a, b) => b.$1.compareTo(a.$1));
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('Activity on your store shows up here.', style: ZT.bodyM.copyWith(color: c.text2)),
      );
    }
    return ZCard(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(children: [
        for (final it in items.take(5))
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
                  Text(_ago(it.$1), style: ZT.caption.copyWith(color: c.text3)),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

String _ago(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'Just now';
  if (m < 60) return '$m min ago';
  if (m < 24 * 60) return '${m ~/ 60} h ago';
  return shortDate(d, time: false);
}

String timeAgo(DateTime d) => _ago(d);
