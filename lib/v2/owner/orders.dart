// Store owner v2 · Orders: order list with status filters, order details for
// each status, cancel confirm and the "marked as ..." toast.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/common.dart';
import '../customer/inbox.dart';
import '../kit/kit.dart';
import 'owner_data.dart';
import 'shell.dart';

ZTone ownerTone(String s) => switch (s) {
      OrderStatus.pending => ZTone.warning,
      OrderStatus.processed => ZTone.info,
      OrderStatus.shipped => ZTone.brand,
      OrderStatus.delivered => ZTone.success,
      _ => ZTone.error,
    };

IconData ownerIcon(String s) => switch (s) {
      OrderStatus.pending => LucideIcons.clock,
      OrderStatus.processed => LucideIcons.packageCheck,
      OrderStatus.shipped => LucideIcons.truck,
      OrderStatus.delivered => LucideIcons.circleCheck,
      _ => LucideIcons.circleX,
    };

String _ago(DateTime d) {
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 24 * 60) return '${m ~/ 60} h ago';
  return shortDate(d, time: false);
}

class OwnerOrderCard extends StatelessWidget {
  const OwnerOrderCard(this.o, {super.key});
  final Orders o;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final name = o.userDetails?.name ?? 'Customer';
    final units = o.lines.fold<int>(0, (a, l) => a + l.quantity);
    final delivery = o.deliveryMethod.toLowerCase().contains('delivery');
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.all(14),
      radius: 24,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2OwnerOrderDetail(orderId: o.id))),
      child: Column(children: [
        Row(children: [
          ZAvatar(name: name, url: o.userDetails?.profileImageUrl, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(orderCode(o.id), style: ZT.labelL.copyWith(color: c.text)),
              Text('$name \u00b7 $units item${units == 1 ? '' : 's'}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
          ZPill(o.status, tone: ownerTone(o.status)),
        ]),
        const SizedBox(height: 10),
        ZDivider(),
        const SizedBox(height: 10),
        Row(children: [
          Icon(delivery ? LucideIcons.truck : LucideIcons.store, size: 14, color: c.text3),
          const SizedBox(width: 6),
          Expanded(
            child: Text('${o.deliveryMethod} \u00b7 ${_ago(o.placedAt.toDate())}',
                style: ZT.caption.copyWith(color: c.text3)),
          ),
          Text(rs(o.totalPrice), style: ZT.priceS.copyWith(color: c.text)),
        ]),
      ]),
    );
  }
}

class V2OwnerOrders extends StatefulWidget {
  const V2OwnerOrders({super.key});
  @override
  State<V2OwnerOrders> createState() => _V2OwnerOrdersState();
}

class _V2OwnerOrdersState extends State<V2OwnerOrders> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final c = ZC.of(context);
    final all = d.orders;
    final waiting = all.where((o) => o.status == OrderStatus.pending).length;
    final list = _status == null ? all : all.where((o) => o.status == _status).toList();
    final today = list.where((o) => DateUtils.isSameDay(o.placedAt.toDate(), DateTime.now())).toList();
    final earlier = list.where((o) => !today.contains(o)).toList();
    return ZHeroScaffold(
      onRefresh: () => d.loadOrders(),
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => OwnerTab.i.go(0)),
            const Spacer(),
            ZCircle(LucideIcons.refreshCw, glass: true, tooltip: 'Refresh', onTap: () => d.loadOrders()),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ORDER MANAGEMENT', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Text('Orders', style: ZT.displayL.copyWith(color: ZC.heroText)),
            const SizedBox(height: 4),
            Text(all.isEmpty ? 'No orders yet' : '${all.length} orders \u00b7 $waiting waiting for you',
                style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
          ]),
        ),
        if (all.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Row(children: [
              ZChip('All \u00b7 ${all.length}', on: _status == null, glass: _status != null,
                  onTap: () => setState(() => _status = null)),
              for (final s in OrderStatus.all) ...[
                const SizedBox(width: 8),
                ZChip('$s \u00b7 ${all.where((o) => o.status == s).length}',
                    on: _status == s, glass: _status != s, onTap: () => setState(() => _status = s)),
              ],
            ]),
          )
        else
          const SizedBox(height: 28),
      ]),
      body: [
        const SizedBox(height: 8),
        if (all.isEmpty)
          const ZEmpty(
              icon: LucideIcons.receipt, title: 'No orders yet', body: 'Orders from customers will appear here.')
        else if (list.isEmpty)
          ZEmpty(icon: LucideIcons.searchX, title: 'Nothing here', body: 'No ${_status!.toLowerCase()} orders.', top: 20)
        else ...[
          if (today.isNotEmpty) ...[
            const ZSection('Today', top: 12),
            for (final o in today) OwnerOrderCard(o),
          ],
          if (earlier.isNotEmpty) ...[
            const ZSection('Earlier', top: 16),
            for (final o in earlier) OwnerOrderCard(o),
          ],
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ detail

class V2OwnerOrderDetail extends StatefulWidget {
  const V2OwnerOrderDetail({super.key, required this.orderId});
  final String orderId;
  @override
  State<V2OwnerOrderDetail> createState() => _V2OwnerOrderDetailState();
}

class _V2OwnerOrderDetailState extends State<V2OwnerOrderDetail> {
  bool _busy = false;

  Future<void> _move(Orders o, String to) async {
    if (to == OrderStatus.cancelled) {
      final ok = await zConfirm(context,
          icon: LucideIcons.circleX,
          title: 'Cancel this order?',
          body: 'Order ${orderCode(o.id)} will be marked Cancelled and the customer will see the new status. This cannot be undone.',
          confirm: 'Cancel order',
          cancel: 'Keep order');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await OwnerData.i.setStatus(o, to);
      if (mounted) zToast(context, 'Order marked as $to');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final o = d.orders.where((x) => x.id == widget.orderId).firstOrNull;
    if (o == null) {
      return const ZPlainScaffold(child: Column(children: [ZTopBar(), Expanded(child: Center(child: Text('Order not found')))]));
    }
    final c = ZC.of(context);
    final next = OrderStatus.next(o.status);
    final user = o.userDetails;
    final name = user?.name ?? 'Customer';
    final steps = OrderStatus.flow;
    final cancelled = o.status == OrderStatus.cancelled;
    DateTime? at(String s) => o.statusHistory.where((h) => h.status == s).firstOrNull?.at.toDate() ??
        (s == OrderStatus.pending ? o.placedAt.toDate() : null);
    final cur = steps.indexOf(o.status);
    final shownSteps = cancelled ? [OrderStatus.pending, OrderStatus.cancelled] : steps;
    final units = o.lines.fold<int>(0, (a, l) => a + l.quantity);
    final subtotal = o.totalPrice - o.deliveryFee;

    return ZHeroScaffold(
      onRefresh: () => d.loadOrders(),
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Row(children: [
              ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
              const Spacer(),
              if (user != null)
                ZCircle(LucideIcons.messageCircle, glass: true, tooltip: 'Message customer', onTap: () => _chat(o)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ORDER DETAILS', style: ZT.overline.copyWith(color: c.heroTextMuted)),
              const SizedBox(height: 6),
              Text(orderCode(o.id), style: ZT.displayL.copyWith(color: ZC.heroText)),
              const SizedBox(height: 4),
              Text('Placed ${shortDate(o.placedAt.toDate())} \u00b7 $units item${units == 1 ? '' : 's'}',
                  style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
              const SizedBox(height: 12),
              Row(children: [
                ZPill(o.status, tone: ownerTone(o.status), solidBg: true),
                const SizedBox(width: 10),
                Text(rs(o.totalPrice), style: ZT.priceL.copyWith(color: ZC.heroText)),
              ]),
            ]),
          ),
        ]),
      ),
      floating: OrderStatus.isFinal(o.status)
          ? null
          : ZActionBar(
              child: Row(children: [
                Expanded(
                  flex: 2,
                  child: ZButton('Mark ${next ?? ''}',
                      icon: ownerIcon(next ?? o.status),
                      loading: _busy,
                      onPressed: next == null || _busy ? null : () => _move(o, next)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ZButton('Cancel',
                      kind: ZBtnKind.dangerSoft,
                      onPressed: _busy ? null : () => _move(o, OrderStatus.cancelled)),
                ),
              ]),
            ),
      body: [
        const SizedBox(height: 12),
        if (OrderStatus.isFinal(o.status))
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: cancelled ? c.errorSoft : c.successSoft, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              Icon(cancelled ? LucideIcons.circleX : LucideIcons.circleCheck,
                  size: 18, color: cancelled ? c.error : c.success),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                    cancelled
                        ? 'This order was cancelled${o.cancelledBy == 'customer' ? ' by the customer' : ''}. No further actions.'
                        : (o.deliveryMethod.toLowerCase().contains('delivery')
                            ? 'Delivered to the customer. Nothing more to do.'
                            : 'Picked up by the customer. Nothing more to do.'),
                    style: ZT.labelM.copyWith(color: cancelled ? c.error : c.success)),
              ),
            ]),
          ),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Order progress', style: ZT.titleS.copyWith(color: c.text)),
            const SizedBox(height: 10),
            for (var i = 0; i < shownSteps.length; i++)
              Builder(builder: (_) {
                final s = shownSteps[i];
                final done = cancelled ? true : i <= cur;
                final now = !cancelled && i == cur;
                final t = at(s);
                final bad = s == OrderStatus.cancelled;
                final col = bad ? c.error : (done ? ZC.primary : c.surface3);
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Column(children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: done ? col : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(color: col, width: 2),
                      ),
                      child: done
                          ? Icon(bad ? LucideIcons.x : LucideIcons.check, size: 13, color: Colors.white)
                          : null,
                    ),
                    if (i < shownSteps.length - 1)
                      Container(width: 2, height: 30, color: i < cur || cancelled ? col : c.surface3),
                  ]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s, style: ZT.labelL.copyWith(color: done ? c.text : c.text3)),
                      Text(t == null ? 'Waiting' : shortDate(t), style: ZT.caption.copyWith(color: c.text3)),
                    ]),
                  ),
                  if (now) const ZPill('Now', tone: ZTone.warning, dot: false),
                ]);
              }),
          ]),
        ),
        const ZSection('Customer', top: 20),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            ZAvatar(name: name, url: user?.profileImageUrl, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: ZT.labelL.copyWith(color: c.text)),
                Text(user?.phoneNumber ?? '', style: ZT.bodyS.copyWith(color: c.text2)),
              ]),
            ),
            if ((user?.phoneNumber ?? '').isNotEmpty)
              ZCircle(LucideIcons.phone,
                  size: 38, iconSize: 17, bg: c.primarySoft, color: c.textBrand,
                  onTap: () => launchUrl(Uri.parse('tel:${user!.phoneNumber}'))),
            const SizedBox(width: 8),
            if (user != null)
              ZCircle(LucideIcons.messageCircle,
                  size: 38, iconSize: 17, bg: ZC.primary, color: Colors.white, onTap: () => _chat(o)),
          ]),
        ),
        const ZSection('Order overview', top: 20),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            ZKV('Date', shortDate(o.placedAt.toDate())),
            ZKV('Delivery method', o.deliveryMethod),
            if ((o.deliveryAddress ?? '').isNotEmpty) ZKV('Address', o.deliveryAddress!),
            ZKV('Delivery fee', rs(o.deliveryFee)),
          ]),
        ),
        const ZSection('Items', top: 20),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (final l in o.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  ZPhoto(l.imageUrl ?? '', width: 48, height: 48, radius: 14, icon: LucideIcons.package),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.name, style: ZT.labelL.copyWith(color: c.text), maxLines: 2),
                      Text('${l.quantity} \u00d7 ${rs(l.unitPrice)}', style: ZT.bodyS.copyWith(color: c.text2)),
                    ]),
                  ),
                  Text(rs(l.unitPrice * l.quantity), style: ZT.priceS.copyWith(color: c.text)),
                ]),
              ),
            ZDivider(),
            const SizedBox(height: 10),
            ZKV('Subtotal', rs(subtotal)),
            ZKV('Delivery', rs(o.deliveryFee)),
            ZKV('Total', rs(o.totalPrice), big: true),
          ]),
        ),
      ],
    );
  }

  void _chat(Orders o) {
    final u = o.userDetails;
    if (u == null) return;
    final chat = OwnerData.i.chats.where((ch) => ch.customerId == u.id).firstOrNull;
    if (chat == null) {
      zToast(context, 'This customer hasn\u2019t started a chat yet. Call them instead.');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => V2Chat(
            chatId: chat.id,
            storeId: o.storeId,
            title: u.name,
            photo: u.profileImageUrl,
            customerId: u.id,
            asOwner: true)));
  }
}
