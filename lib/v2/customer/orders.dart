// Customer v2 · Orders: in progress / past, order detail with tracking,
// cancel dialog, empty and guest states.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/OrderProvider.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import 'common.dart';
import 'inbox.dart';

ZPill orderPill(Orders o) {
  final label = OrderStatus.customerLabel(o.status, o.deliveryMethod);
  final tone = switch (o.status) {
    OrderStatus.pending => ZTone.warning,
    OrderStatus.processed || OrderStatus.shipped => ZTone.brand,
    OrderStatus.delivered => ZTone.success,
    _ => ZTone.error,
  };
  return ZPill(o.status == OrderStatus.pending ? 'Pending' : label, tone: tone);
}

class V2Orders extends StatefulWidget {
  const V2Orders({super.key});
  @override
  State<V2Orders> createState() => _V2OrdersState();
}

class _V2OrdersState extends State<V2Orders> {
  int _tab = 0;
  List<Orders>? _orders;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final u = context.read<CustomUserProvider>().user;
    if (u == null) return;
    final l = await context.read<OrderProvider>().fetchUserOrdersAcrossStores(u.id);
    if (mounted) setState(() => _orders = l);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final user = context.watch<CustomUserProvider>().user;
    final all = _orders ?? [];
    final active = all.where((o) => !OrderStatus.isFinal(o.status)).toList();
    final past = all.where((o) => OrderStatus.isFinal(o.status)).toList();
    final list = _tab == 0 ? active : past;

    final hero = Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('TRACK & REORDER', style: ZT.overline.copyWith(color: c.heroTextMuted)),
        const SizedBox(height: 6),
        Text('Orders', style: ZT.displayXL.copyWith(color: Colors.white)),
        if (user != null) ...[
          const SizedBox(height: 18),
          ZSegmented(
            glass: true,
            items: [active.isEmpty ? 'In progress' : 'In progress (${active.length})', 'Past'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        ],
      ]),
    );

    if (user == null) {
      return ZHeroScaffold(hero: hero, body: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: ZCard(
            child: Column(children: [
              const ZEmpty(
                  icon: LucideIcons.logIn,
                  title: 'Sign in to see your orders',
                  body: 'Track deliveries, reorder favourites and message shops about your orders.',
                  top: 8),
              ZButton('Sign in', onPressed: () => Navigator.of(context).pushNamed('/login')),
              const SizedBox(height: 10),
              ZButton('Create an account',
                  kind: ZBtnKind.muted, onPressed: () => Navigator.of(context).pushNamed('/createAccount')),
              ZLink('Keep browsing as a guest', onTap: () => BagTabRequest.i.open(0)),
            ]),
          ),
        ),
      ]);
    }

    return ZHeroScaffold(
      hero: hero,
      onRefresh: _load,
      body: [
        if (_orders == null)
          for (var i = 0; i < 2; i++)
            const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 4), child: ZSkeleton(height: 190, radius: 28))
        else if (list.isEmpty)
          ZEmpty(
            icon: LucideIcons.package,
            title: _tab == 0 ? 'No orders in progress' : 'No past orders yet',
            body: 'When you place an order, you can track it here.',
            button: 'Start shopping',
            buttonIcon: LucideIcons.compass,
            onButton: () => BagTabRequest.i.open(1),
          )
        else
          for (final o in list)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: _OrderCard(order: o, onChanged: _load),
            ),
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onChanged});
  final Orders order;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final o = order;
    final step = OrderStatus.flow.indexOf(o.status);
    final final_ = OrderStatus.isFinal(o.status);
    final storeImg = o.storeDetails?.imageUrl;
    void open() => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => V2OrderDetail(order: o)))
        .then((_) => onChanged());
    return ZCard(
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ZPhoto(storeImg, width: 36, height: 36, radius: 10, icon: LucideIcons.store),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.storeName, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.titleS.copyWith(color: c.text)),
              Text('${orderCode(o.id)} · ${shortDate(o.placedAt.toDate())}',
                  maxLines: 1, style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12)),
            ]),
          ),
          orderPill(o),
        ]),
        if (!final_) ...[
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                      color: i <= step ? ZC.primary : c.surface2, borderRadius: BorderRadius.circular(2)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Text(_progressLine(o), style: ZT.labelM.copyWith(color: c.textBrand)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          SizedBox(
            width: 30.0 + (o.lines.length.clamp(1, 3) - 1) * 18,
            height: 34,
            child: Stack(children: [
              for (final (i, l) in o.lines.take(3).indexed)
                Positioned(
                  left: i * 18.0,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.surface, width: 2)),
                    child: ClipOval(child: ZPhoto(l.imageUrl, width: 30, height: 30)),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${o.itemCount} item${o.itemCount == 1 ? '' : 's'}${final_ ? ' · ${o.isHomeDelivery ? 'Delivery' : 'Pickup'}' : ''}',
              style: ZT.bodyS.copyWith(color: c.text2),
            ),
          ),
          Text(rs(o.totalPrice), style: ZT.priceS.copyWith(color: c.text)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          if (!final_ && o.canCustomerCancel) ...[
            Expanded(
              child: ZButton('Cancel order', kind: ZBtnKind.dangerSoft, small: true, height: 44, onPressed: () async {
                if (await cancelOrder(context, o)) onChanged();
              }),
            ),
            const SizedBox(width: 10),
            Expanded(child: ZButton('View details', kind: ZBtnKind.dark, small: true, height: 44, onPressed: open)),
          ] else if (!final_) ...[
            Expanded(
              child: ZButton('Message', kind: ZBtnKind.muted, small: true, height: 44, onPressed: () => messageShop(context, o)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: ZButton('Track order',
                    icon: LucideIcons.navigation, small: true, height: 44, onPressed: open)),
          ] else ...[
            Expanded(child: ZButton('Details', kind: ZBtnKind.muted, small: true, height: 44, onPressed: open)),
            const SizedBox(width: 10),
            Expanded(
              child: ZButton('Order again',
                  icon: LucideIcons.rotateCcw, small: true, height: 44, onPressed: () => orderAgain(context, o)),
            ),
          ],
        ]),
      ]),
    );
  }
}

String _progressLine(Orders o) {
  switch (o.status) {
    case OrderStatus.pending:
      return 'Waiting for the shop to accept';
    case OrderStatus.processed:
      return 'The shop is preparing your order';
    case OrderStatus.shipped:
      return o.isHomeDelivery ? 'On the way to you' : 'Ready to collect at the shop';
    default:
      return OrderStatus.customerLabel(o.status, o.deliveryMethod);
  }
}

Future<bool> cancelOrder(BuildContext context, Orders o) async {
  final yes = await zConfirm(context,
      icon: LucideIcons.circleX,
      title: 'Cancel this order?',
      body: '${o.storeName} won\u2019t prepare order ${orderCode(o.id)}. You can\u2019t undo this.',
      confirm: 'Cancel order',
      cancel: 'Keep order');
  if (!yes || !context.mounted) return false;
  try {
    await context.read<OrderProvider>().cancelOrderAsCustomer(o);
    if (context.mounted) zToast(context, 'Order cancelled');
    return true;
  } catch (e) {
    if (context.mounted) zToast(context, friendlyError(e), error: true);
    return false;
  }
}

void messageShop(BuildContext context, Orders o) {
  final u = context.read<CustomUserProvider>().user;
  if (u == null) return;
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => V2Chat(
          storeId: o.storeId, title: o.storeName, photo: o.storeDetails?.imageUrl ?? '', customerId: u.id)));
}

/// Puts an order's items back in the bag (only those still on sale).
Future<void> orderAgain(BuildContext context, Orders o) async {
  final store = context.read<StoreProvider>().stores.where((s) => s.id == o.storeId).firstOrNull ??
      await context.read<StoreProvider>().fetchStore(o.storeId);
  if (!context.mounted) return;
  if (store == null) return zToast(context, 'This shop is no longer on ZING', error: true);
  var added = 0;
  for (final l in o.lines) {
    final p = store.products.where((x) => x.id == l.productId).firstOrNull;
    if (p == null || !p.inStock) continue;
    if (await addToBag(context, p, store, qty: l.quantity.clamp(1, p.quantity), toast: false)) added++;
    if (!context.mounted) return;
  }
  if (!context.mounted) return;
  if (added == 0) {
    zToast(context, 'None of these items are available right now', error: true);
  } else {
    zToast(context, 'Added $added item${added == 1 ? '' : 's'} to your bag',
        action: 'View bag', onAction: () => BagTabRequest.i.open(2));
  }
}

// ================================================================= order detail

class V2OrderDetail extends StatefulWidget {
  const V2OrderDetail({super.key, required this.order});
  final Orders order;
  @override
  State<V2OrderDetail> createState() => _V2OrderDetailState();
}

class _V2OrderDetailState extends State<V2OrderDetail> {
  late Orders _o = widget.order;

  Future<void> _reload() async {
    final u = context.read<CustomUserProvider>().user;
    if (u == null) return;
    final l = await context.read<OrderProvider>().fetchUserOrdersAcrossStores(u.id);
    final f = l.where((x) => x.id == _o.id).firstOrNull;
    if (f != null && mounted) setState(() => _o = f);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final o = _o;
    final pickup = !o.isHomeDelivery;
    final cancelled = o.status == OrderStatus.cancelled;
    final (title, body, icon) = switch (o.status) {
      OrderStatus.pending => (
          'Order pending',
          'Waiting for the shop to accept your order. You can cancel until then.',
          LucideIcons.clock
        ),
      OrderStatus.processed => ('Being prepared', 'The shop accepted your order and is getting it ready.', LucideIcons.chefHat),
      OrderStatus.shipped => pickup
          ? ('Ready for pickup', 'Show your order number at the counter.', LucideIcons.store)
          : ('On the way', 'The shop is delivering your order. Keep your phone close.', LucideIcons.bike),
      OrderStatus.delivered => (pickup ? 'Collected' : 'Delivered', 'Thanks for shopping local.', LucideIcons.packageCheck),
      _ => (
          'Order cancelled',
          o.cancelledBy == 'customer'
              ? 'You cancelled this order.'
              : 'The ${o.cancelledBy == 'admin' ? 'ZING team' : 'shop'} cancelled this order.',
          LucideIcons.circleX
        ),
    };
    final steps = OrderStatus.flow;
    final cur = steps.indexOf(o.status);
    DateTime? at(String s) => o.statusHistory.where((h) => h.status == s).firstOrNull?.at.toDate() ??
        (s == OrderStatus.pending ? o.placedAt.toDate() : null);

    return ZPlainScaffold(
      floating: ZActionBar(
        child: Row(children: [
          if (o.canCustomerCancel)
            Expanded(
              child: ZButton('Cancel order', kind: ZBtnKind.dangerSoft, onPressed: () async {
                if (await cancelOrder(context, o)) _reload();
              }),
            )
          else
            Expanded(
              child: ZButton('Message shop',
                  kind: ZBtnKind.muted, icon: LucideIcons.messageCircle, onPressed: () => messageShop(context, o)),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: o.canCustomerCancel
                ? ZButton('Message shop', icon: LucideIcons.messageCircle, onPressed: () => messageShop(context, o))
                : ZButton('Order again', icon: LucideIcons.rotateCcw, onPressed: () => orderAgain(context, o)),
          ),
        ]),
      ),
      child: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(padding: const EdgeInsets.only(bottom: 140), children: [
          ZTopBar(actions: [ZCircle(LucideIcons.messageCircle, onTap: () => messageShop(context, o))]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(children: [
                const Positioned.fill(child: ZAurora(stars: false)),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                        child: Text('Order ${orderCode(o.id)}', style: ZT.labelS.copyWith(color: Colors.white)),
                      ),
                      const Spacer(),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle),
                        child: Icon(icon, size: 20, color: Colors.white),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    Text(title, style: ZT.displayL.copyWith(color: Colors.white)),
                    const SizedBox(height: 6),
                    Text(body, style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
                    const SizedBox(height: 12),
                    Row(children: [
                      ZPhoto(o.storeDetails?.imageUrl, width: 22, height: 22, radius: 6, icon: LucideIcons.store),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${o.storeName} · ${shortDate(o.placedAt.toDate())} · ${pickup ? 'Pickup' : 'Delivery'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZT.labelS.copyWith(color: Colors.white),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
          if (!cancelled) ...[
            const ZSection('Tracking'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ZCard(
                child: Column(children: [
                  for (final (i, s) in steps.indexed)
                    _Step(
                      label: OrderStatus.customerLabel(s, o.deliveryMethod),
                      time: at(s),
                      state: i < cur ? 2 : (i == cur ? 1 : 0),
                      last: i == steps.length - 1,
                      icon: i == cur ? icon : null,
                    ),
                ]),
              ),
            ),
          ],
          ZSection(pickup ? 'Pickup' : 'Delivery to'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZCard(
              radius: 24,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                ZIconTile(pickup ? LucideIcons.store : LucideIcons.truck, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    pickup ? 'Collect from ${o.storeName}' : (o.deliveryAddress ?? 'Your address'),
                    style: ZT.bodyM.copyWith(color: c.text),
                  ),
                ),
              ]),
            ),
          ),
          ZSection('Items · ${o.itemCount}'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZCard(
              child: Column(children: [
                for (final l in o.lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      ZPhoto(l.imageUrl, width: 48, height: 48, radius: 14),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: c.text)),
                          Text('×${l.quantity} · ${rs(l.unitPrice)}', style: ZT.bodyS.copyWith(color: c.text2)),
                        ]),
                      ),
                      Text(rs(l.total), style: ZT.labelM.copyWith(color: c.text)),
                    ]),
                  ),
                const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: ZDivider()),
                ZKV('Subtotal', rs(o.totalPrice - o.deliveryFee)),
                ZKV('Delivery', o.deliveryFee > 0 ? rs(o.deliveryFee) : 'Free'),
                ZKV('Total', rs(o.totalPrice), big: true),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.time, required this.state, required this.last, this.icon});
  final String label;
  final DateTime? time;
  final int state; // 0 todo, 1 current, 2 done
  final bool last;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final done = state == 2, curr = state == 1;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: done ? ZC.primary : (curr ? c.primarySoft : c.surface2),
              shape: BoxShape.circle,
              border: curr ? Border.all(color: ZC.primary, width: 1.5) : null,
            ),
            child: done
                ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                : (curr ? Icon(icon ?? LucideIcons.circle, size: 13, color: ZC.primary) : null),
          ),
          if (!last)
            Expanded(
              child: Container(width: 3, color: done ? ZC.primary : c.surface2, margin: const EdgeInsets.symmetric(vertical: 2)),
            ),
        ]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ZT.labelL.copyWith(color: state == 0 ? c.text3 : c.text)),
              Text(time == null ? '—' : shortDate(time!),
                  style: ZT.bodyS.copyWith(color: curr ? c.textBrand : c.text3, fontSize: 12)),
            ]),
          ),
        ),
      ]),
    );
  }
}
