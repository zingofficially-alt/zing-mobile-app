// Admin v2 · Orders: all orders with search and status filters, orders by
// one user, order detail (delivered / cancelled) and the empty state.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/common.dart';
import '../kit/kit.dart';
import '../owner/orders.dart' show ownerTone;
import 'admin_data.dart';
import 'shell.dart';

class AdminOrderRow extends StatelessWidget {
  const AdminOrderRow(this.o, {super.key});
  final Orders o;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final buyer = o.userDetails?.name ?? 'Customer';
    final delivery = o.deliveryMethod.toLowerCase().contains('delivery');
    final cancelled = o.status == OrderStatus.cancelled;
    final d = o.placedAt.toDate();
    final today = DateUtils.isSameDay(d, DateTime.now());
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.all(14),
      radius: 22,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminOrderDetail(orderId: o.id))),
      child: Row(children: [
        ZIconTile(cancelled ? LucideIcons.receiptText : (delivery ? LucideIcons.truck : LucideIcons.shoppingBag),
            bg: cancelled ? c.errorSoft : null, fg: cancelled ? c.error : null),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(orderCode(o.id), style: ZT.labelL.copyWith(color: c.text)),
              const SizedBox(width: 6),
              Text(today ? shortDate(d).split(', ').last : shortDate(d, time: false),
                  style: ZT.caption.copyWith(color: c.text3)),
            ]),
            Text('$buyer \u2192 ${o.storeName}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(rs(o.totalPrice), style: ZT.priceS.copyWith(color: c.text)),
          const SizedBox(height: 4),
          ZPill(o.status, tone: ownerTone(o.status)),
        ]),
      ]),
    );
  }
}

class V2AdminOrders extends StatefulWidget {
  const V2AdminOrders({super.key});
  @override
  State<V2AdminOrders> createState() => _V2AdminOrdersState();
}

class _V2AdminOrdersState extends State<V2AdminOrders> {
  String? _status;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final week = d.orders.where((o) => o.placedAt.toDate().isAfter(weekAgo)).toList();
    final value = week.where((o) => o.status != OrderStatus.cancelled).fold<double>(0, (a, o) => a + o.totalPrice);
    final q = _q.toLowerCase().replaceAll('#', '');
    final list = d.orders.where((o) {
      if (_status != null && o.status != _status) return false;
      if (q.isEmpty) return true;
      return orderCode(o.id).toLowerCase().contains(q) ||
          (o.userDetails?.name ?? '').toLowerCase().contains(q) ||
          o.storeName.toLowerCase().contains(q);
    }).toList();
    final today = list.where((o) => DateUtils.isSameDay(o.placedAt.toDate(), DateTime.now())).toList();
    final earlier = list.where((o) => !today.contains(o)).toList();
    int n(String? s) => s == null ? d.orders.length : d.orders.where((o) => o.status == s).length;

    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminTitle(
            over: 'Marketplace', title: 'Orders', sub: '${week.length} this week \u00b7 ${rs(value)} order value'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: GlassSearch(hint: 'Search order # or customer', onChanged: (v) => setState(() => _q = v)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            ZChip('All ${n(null)}', on: _status == null, glass: _status != null, onTap: () => setState(() => _status = null)),
            for (final s in OrderStatus.all)
              ZChip('$s ${n(s)}', on: _status == s, glass: _status != s, onTap: () => setState(() => _status = s)),
          ]),
        ),
      ]),
      body: [
        const SizedBox(height: 8),
        if (d.loading && d.orders.isEmpty)
          for (var i = 0; i < 5; i++)
            const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 0), child: ZSkeleton(height: 70, radius: 22))
        else if (list.isEmpty)
          ZEmpty(
            icon: LucideIcons.packageCheck,
            title: _status == null ? 'No orders found' : 'No ${_status!.toLowerCase()} orders',
            body: _status == OrderStatus.pending ? 'Every store has processed its orders. Nice.' : 'Try another filter or search.',
          )
        else ...[
          if (today.isNotEmpty) ...[
            ZSection('Today', sub: '${today.length} orders', top: 12),
            for (final o in today) AdminOrderRow(o),
          ],
          if (earlier.isNotEmpty) ...[
            const ZSection('Earlier', top: 16),
            for (final o in earlier.take(150)) AdminOrderRow(o),
          ],
        ],
      ],
    );
  }
}

class V2AdminOrdersByUser extends StatelessWidget {
  const V2AdminOrdersByUser({super.key, required this.userId});
  final String userId;
  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final c = ZC.of(context);
    final u = d.user(userId);
    final list = d.ordersOf(userId);
    final total = list.where((o) => o.status != OrderStatus.cancelled).fold<double>(0, (a, o) => a + o.totalPrice);
    return ZHeroScaffold(
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Text('Orders by user', style: ZT.titleL.copyWith(color: ZC.heroText)),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            ZAvatar(name: u?.name ?? 'User', url: u?.profileImageUrl, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u?.name ?? 'User', style: ZT.labelL.copyWith(color: const Color(0xFF0D0D15))),
                Text('${list.length} orders \u00b7 ${rs(total)} in total',
                    style: ZT.bodyS.copyWith(color: const Color(0xFF5C5C70))),
              ]),
            ),
            ZCircle(LucideIcons.x, size: 32, iconSize: 15, bg: const Color(0xFFECECF3), color: const Color(0xFF0D0D15),
                onTap: () => Navigator.pop(context)),
          ]),
        ),
      ]),
      body: [
        const ZSection('Most recent', top: 16),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('No orders yet.', style: ZT.bodyM.copyWith(color: c.text2)),
          )
        else
          for (final o in list) AdminOrderRow(o),
      ],
    );
  }
}

class V2AdminOrderDetail extends StatelessWidget {
  const V2AdminOrderDetail({super.key, required this.orderId});
  final String orderId;
  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final o = d.orders.where((x) => x.id == orderId).firstOrNull;
    if (o == null) {
      return const ZPlainScaffold(child: Column(children: [ZTopBar(), Expanded(child: Center(child: Text('Order not found')))]));
    }
    final c = ZC.of(context);
    final cancelled = o.status == OrderStatus.cancelled;
    final steps = cancelled ? [OrderStatus.pending, OrderStatus.cancelled] : OrderStatus.flow;
    final cur = OrderStatus.flow.indexOf(o.status);
    DateTime? at(String s) => o.statusHistory.where((h) => h.status == s).firstOrNull?.at.toDate() ??
        (s == OrderStatus.pending ? o.placedAt.toDate() : null);
    final units = o.lines.fold<int>(0, (a, l) => a + l.quantity);
    Widget stat(String v, String k) => Expanded(
          child: Column(children: [
            Text(v, style: ZT.titleS.copyWith(color: ZC.heroText)),
            Text(k, style: ZT.caption.copyWith(color: c.heroTextMuted)),
          ]),
        );
    final by = switch (o.cancelledBy) { 'customer' => 'by the customer', 'admin' => 'by an admin', _ => 'by store' };
    return ZHeroScaffold(
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
            const Spacer(),
            ZCircle(LucideIcons.copy, glass: true, tooltip: 'Copy order number', onTap: () {
              Clipboard.setData(ClipboardData(text: orderCode(o.id)));
              zToast(context, 'Order number copied');
            }),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ORDER', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Text(orderCode(o.id), style: ZT.displayL.copyWith(color: ZC.heroText)),
            Text('Placed ${shortDate(o.placedAt.toDate())} \u00b7 ${o.deliveryMethod}',
                style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 10),
            ZPill(o.status, tone: ownerTone(o.status), solidBg: true),
          ]),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 16, 20, 36),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(children: [
            stat(rs(o.totalPrice), 'Total'),
            stat('$units', 'Items'),
            stat('Cash', 'Payment'),
          ]),
        ),
      ]),
      floating: OrderStatus.isFinal(o.status)
          ? null
          : ZActionBar(
              child: ZButton('Cancel order', kind: ZBtnKind.dangerSoft, icon: LucideIcons.circleX, onPressed: () async {
                final ok = await zConfirm(context,
                    icon: LucideIcons.circleX,
                    title: 'Cancel this order?',
                    body: 'The customer and the store will see it as cancelled by ZING. This cannot be undone.',
                    confirm: 'Cancel order',
                    cancel: 'Keep order');
                if (!ok) return;
                try {
                  await d.cancelOrder(o);
                  if (context.mounted) zToast(context, 'Order cancelled');
                } catch (e) {
                  if (context.mounted) zToast(context, friendlyError(e), error: true);
                }
              }),
            ),
      body: [
        const ZSection('Progress', top: 16),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (var i = 0; i < steps.length; i++)
              Builder(builder: (_) {
                final s = steps[i];
                final bad = s == OrderStatus.cancelled;
                final done = cancelled || i <= cur;
                final col = bad ? c.error : (done ? c.success : c.surface3);
                final t = at(s);
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Column(children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                          color: done ? col : Colors.transparent, shape: BoxShape.circle, border: Border.all(color: col, width: 2)),
                      child: done ? Icon(bad ? LucideIcons.x : LucideIcons.check, size: 13, color: Colors.white) : null,
                    ),
                    if (i < steps.length - 1) Container(width: 2, height: 28, color: col),
                  ]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(bad ? 'Cancelled $by' : s, style: ZT.labelL.copyWith(color: done ? c.text : c.text3)),
                      Text(t == null ? 'Waiting' : shortDate(t), style: ZT.caption.copyWith(color: c.text3)),
                    ]),
                  ),
                ]);
              }),
          ]),
        ),
        const ZSection('People'),
        ZGroup([
          ZRow(LucideIcons.user, o.userDetails?.name ?? 'Customer', sub: o.userDetails?.phoneNumber, chevron: false),
          ZRow(LucideIcons.store, o.storeName, sub: 'Store', chevron: false),
          if ((o.deliveryAddress ?? '').isNotEmpty) ZRow(LucideIcons.mapPin, 'Deliver to', sub: o.deliveryAddress, chevron: false),
        ]),
        const ZSection('Items'),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (final l in o.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  ZIconTile(LucideIcons.package, size: 40, bg: c.surface2, fg: c.text2),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.name, style: ZT.labelL.copyWith(color: c.text)),
                      Text('Qty ${l.quantity}', style: ZT.bodyS.copyWith(color: c.text2)),
                    ]),
                  ),
                  Text(rs(l.unitPrice * l.quantity), style: ZT.priceS.copyWith(color: c.text)),
                ]),
              ),
            ZDivider(),
            const SizedBox(height: 8),
            ZKV('Delivery', rs(o.deliveryFee)),
            ZKV('Total', rs(o.totalPrice), big: true),
          ]),
        ),
      ],
    );
  }
}
