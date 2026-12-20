// Admin v2 · Stores: live / expired / hidden lists, waiting-for-access and
// renewing-soon cards, store detail with visibility controls, give access and
// hide confirm.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/common.dart';
import '../kit/kit.dart';
import 'admin_data.dart';
import 'shell.dart';
import 'users.dart';

class V2AdminStores extends StatefulWidget {
  const V2AdminStores({super.key});
  @override
  State<V2AdminStores> createState() => _V2AdminStoresState();
}

class _V2AdminStoresState extends State<V2AdminStores> {
  int _tab = 0;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final c = ZC.of(context);
    final q = _q.toLowerCase();
    bool match(Store s) =>
        q.isEmpty || s.name.toLowerCase().contains(q) || s.owner.name.toLowerCase().contains(q);
    final live = d.stores.where((s) => d.storeState(s) == 'live' || d.storeState(s) == 'waiting').where(match).toList();
    final expired = d.stores.where((s) => d.storeState(s) == 'expired').where(match).toList();
    final hidden = d.stores.where((s) => d.storeState(s) == 'hidden').where(match).toList();
    final waiting = live.where((s) => d.storeState(s) == 'waiting').toList();
    final renewing = live.where((s) {
      final until = d.accessUntil(s.owner.id);
      return d.storeState(s) == 'live' && until != null && until.difference(DateTime.now()).inDays <= 30;
    }).toList()
      ..sort((a, b) => d.accessUntil(a.owner.id)!.compareTo(d.accessUntil(b.owner.id)!));
    final liveCount = d.stores.where((s) => d.storeState(s) == 'live').length;

    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminTitle(over: 'Marketplace', title: 'Stores', sub: '${d.stores.length} stores \u00b7 $liveCount live right now'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: GlassSearch(hint: 'Search store or owner', onChanged: (v) => setState(() => _q = v)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          child: ZSegmented(
            glass: true,
            items: ['Live ${live.length}', 'Expired ${expired.length}', 'Hidden ${hidden.length}'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ),
      ]),
      body: [
        const SizedBox(height: 8),
        if (_tab == 0) ...[
          if (waiting.isNotEmpty)
            ZCard(
              margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              padding: const EdgeInsets.all(14),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => V2AdminStore(storeId: waiting.first.id!))),
              child: Row(children: [
                ZIconTile(LucideIcons.hourglass, bg: c.infoSoft, fg: c.info),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${waiting.length} store${waiting.length == 1 ? '' : 's'} waiting for access',
                        style: ZT.labelL.copyWith(color: c.text)),
                    Text('Registered but the fee isn\u2019t paid yet', style: ZT.bodyS.copyWith(color: c.text2)),
                  ]),
                ),
                ZBadge('${waiting.length}', color: c.info),
                const SizedBox(width: 6),
                Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
              ]),
            ),
          if (renewing.isNotEmpty) ...[
            const ZSection('Renewing soonest', sub: 'Access lapses 30 days after the last payment', top: 20),
            for (final s in renewing) _StoreRow(s),
          ],
          ZSection('All live stores', top: 20),
          if (live.isEmpty)
            const ZEmpty(icon: LucideIcons.store, title: 'No live stores', body: 'Stores show here once they have access.', top: 10)
          else
            for (final s in live) _StoreRow(s),
        ] else if (_tab == 1) ...[
          const ZSection('Hidden until they renew', sub: 'Shoppers can\u2019t see these stores', top: 16),
          if (expired.isEmpty)
            const ZEmpty(icon: LucideIcons.calendarCheck, title: 'No expired stores', body: 'Every store is paid up.', top: 10)
          else
            for (final s in expired) _StoreRow(s),
        ] else ...[
          if (hidden.isEmpty)
            const ZEmpty(
                icon: LucideIcons.eyeOff,
                title: 'No hidden stores',
                body: 'Stores you hide by hand show up here, so you can show them again.')
          else ...[
            const ZSection('Hidden by an admin', top: 16),
            for (final s in hidden) _StoreRow(s),
          ],
        ],
      ],
    );
  }
}

(String, ZTone) _statePill(String state) => switch (state) {
      'live' => ('Live', ZTone.success),
      'waiting' => ('Waiting for access', ZTone.info),
      'expired' => ('Expired', ZTone.warning),
      _ => ('Hidden', ZTone.error),
    };

class _StoreRow extends StatelessWidget {
  const _StoreRow(this.s);
  final Store s;
  @override
  Widget build(BuildContext context) {
    final d = context.read<AdminData>();
    final c = ZC.of(context);
    final state = d.storeState(s);
    final (label, tone) = _statePill(state);
    final until = d.accessUntil(s.owner.id);
    final line = switch (state) {
      'expired' => 'Expired ${dayMonthYear(until)} \u00b7 ${ago(until)}',
      'waiting' => 'Fee not paid yet',
      'hidden' => 'Hidden by an admin',
      _ => until == null ? 'Access on' : 'Access until ${dayMonthYear(until)}',
    };
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.all(14),
      radius: 22,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminStore(storeId: s.id!))),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: ZC.primary, borderRadius: BorderRadius.circular(14)),
          child: Text(initials(s.name), style: ZT.labelL.copyWith(color: Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.name, style: ZT.labelL.copyWith(color: c.text)),
            Text('${s.owner.name} \u00b7 ${s.category}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
            Text(line, style: ZT.caption.copyWith(color: c.text3)),
          ]),
        ),
        ZPill(label, tone: tone),
      ]),
    );
  }
}

// ------------------------------------------------------------ store detail

class V2AdminStore extends StatefulWidget {
  const V2AdminStore({super.key, required this.storeId});
  final String storeId;
  @override
  State<V2AdminStore> createState() => _V2AdminStoreState();
}

class _V2AdminStoreState extends State<V2AdminStore> {
  bool _busy = false;

  Future<void> _giveAccess(AdminData d, CustomUser owner, Store s) async {
    setState(() => _busy = true);
    try {
      await d.setAccess(owner, true);
      if (mounted) zToast(context, '${s.name} is live', action: 'Undo', onAction: () => d.setAccess(owner, false));
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setVisible(AdminData d, Store s, bool on) async {
    if (!on) {
      final ok = await zConfirm(context,
          icon: LucideIcons.eyeOff,
          tone: ZTone.warning,
          title: 'Hide ${s.name}?',
          body: 'Shoppers won\u2019t see this store or its products until you show it again. The owner keeps their account.',
          confirm: 'Hide store',
          danger: false);
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await d.setStoreVisible(s, on);
      if (mounted) zToast(context, on ? '${s.name} is visible' : '${s.name} is hidden');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final s = d.stores.where((x) => x.id == widget.storeId).firstOrNull;
    if (s == null) {
      return const ZPlainScaffold(child: Column(children: [ZTopBar(), Expanded(child: Center(child: Text('Store not found')))]));
    }
    final c = ZC.of(context);
    final owner = d.user(s.owner.id);
    final state = d.storeState(s);
    final (label, tone) = _statePill(state);
    final pay = d.lastPayment[s.owner.id];
    final until = d.accessUntil(s.owner.id);
    final now = DateTime.now();
    final ordersThisMonth = d.orders
        .where((o) => o.storeId == s.id && o.placedAt.toDate().isAfter(DateTime(now.year, now.month)))
        .length;
    final needsAccess = owner != null && !owner.storeAccess;

    Widget stat(String v, String k) => Expanded(
          child: Column(children: [
            Text(v, style: ZT.titleS.copyWith(color: ZC.heroText)),
            Text(k, style: ZT.caption.copyWith(color: c.heroTextMuted)),
          ]),
        );

    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
            const Spacer(),
            ZCircle(LucideIcons.ellipsisVertical, glass: true, onTap: () => showZSheet(context,
                builder: (ctx) => ZGroup([
                      if (owner != null)
                        ZRow(LucideIcons.user, 'Open owner', onTap: () {
                          Navigator.pop(ctx);
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminUser(userId: owner.id)));
                        }),
                      ZRow(LucideIcons.phone, 'Call store', sub: s.phoneNumber, onTap: () {
                        Navigator.pop(ctx);
                        launchUrl(Uri.parse('tel:${s.phoneNumber}'));
                      }),
                      ZRow(LucideIcons.mapPin, 'Open in Maps', onTap: () {
                        Navigator.pop(ctx);
                        launchUrl(
                            Uri.parse(
                                'https://www.google.com/maps/search/?api=1&query=${s.location.latitude},${s.location.longitude}'),
                            mode: LaunchMode.externalApplication);
                      }),
                    ], margin: EdgeInsets.zero))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.warning, borderRadius: BorderRadius.circular(18)),
              child: Text(initials(s.name), style: ZT.titleM.copyWith(color: Colors.white)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: ZT.titleL.copyWith(color: ZC.heroText)),
                Text('${s.owner.name} \u00b7 ${s.category}', style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
                const SizedBox(height: 6),
                ZPill(label, tone: tone, solidBg: true),
              ]),
            ),
          ]),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(children: [
            stat(monthYear(d.joined[s.owner.id]), 'Registered'),
            stat('$ordersThisMonth', 'Orders \u00b7 this month'),
            stat(until == null ? '\u2014' : dayMonthYear(until).split(' ').take(2).join(' '), 'Access until'),
          ]),
        ),
      ]),
      floating: needsAccess
          ? ZActionBar(
              child: Row(children: [
                Expanded(child: ZButton('Not now', kind: ZBtnKind.muted, onPressed: () => Navigator.pop(context))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ZButton('Give access',
                      icon: LucideIcons.check, loading: _busy, onPressed: _busy ? null : () => _giveAccess(d, owner, s)),
                ),
              ]),
            )
          : null,
      body: [
        const SizedBox(height: 12),
        if (needsAccess)
          Container(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Icon(LucideIcons.info, size: 16, color: c.info),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    'The ${rs(d.fee)} registration fee hasn\u2019t been paid. Give access only if it was paid another way.',
                    style: ZT.bodyS.copyWith(color: c.info)),
              ),
            ]),
          ),
        const ZSection('Visibility', top: 12),
        ZGroup([
          ZRow(LucideIcons.keyRound, 'Store access',
              sub: owner?.storeAccess ?? false ? 'Owner can sell; fee is paid' : 'Owner can\u2019t sell yet',
              toggle: owner?.storeAccess ?? false,
              onToggle: owner == null || _busy
                  ? null
                  : (v) async {
                      if (v) return _giveAccess(d, owner, s);
                      final ok = await zConfirm(context,
                          title: 'Turn off store access?',
                          body: 'The owner can\u2019t sell and their store is hidden until access is turned on again.',
                          confirm: 'Turn off');
                      if (!ok) return;
                      await d.setAccess(owner, false);
                    }),
          ZRow(LucideIcons.eye, 'Show to shoppers',
              sub: 'Visible on Home and Explore',
              toggle: s.isActive,
              onToggle: _busy ? null : (v) => _setVisible(d, s, v)),
          ZRow(LucideIcons.banknote, 'Last payment',
              sub: pay == null ? 'No payment yet' : '${rs(pay.amount)} \u00b7 ${dayMonthYear(pay.paymentDate.toDate())}',
              chevron: false),
        ]),
        const ZSection('Details'),
        ZGroup([
          ZRow(LucideIcons.tag, 'Category', value: s.category, chevron: false),
          ZRow(LucideIcons.phone, 'Phone', value: s.phoneNumber, chevron: false),
          ZRow(LucideIcons.truck, 'Delivery',
              value: (s.deliveryOptions ?? []).isEmpty ? '\u2014' : s.deliveryOptions!.join(', '), chevron: false),
          ZRow(LucideIcons.package, 'Products', value: '${s.products.length}', chevron: false),
          ZRow(LucideIcons.star, 'Rating',
              value: s.ratingAvg == null ? '\u2014' : '${s.ratingAvg!.toStringAsFixed(1)} (${storeRatingCount(s)})',
              chevron: false),
        ]),
        if (s.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Text(s.description, style: ZT.bodyS.copyWith(color: c.text2)),
          ),
        if (needsAccess) const SizedBox(height: 60),
      ],
    );
  }
}
