// Customer v2 · Product details (in stock, sold out, added to bag).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zing/Service/RecommendationProvider.dart';

import '../kit/kit.dart';
import 'bag.dart';
import 'common.dart';
import 'store.dart';

class V2Product extends StatefulWidget {
  const V2Product({super.key, required this.item});
  final ShopItem item;
  @override
  State<V2Product> createState() => _V2ProductState();
}

class _V2ProductState extends State<V2Product> {
  int _qty = 1;
  bool _more = false, _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<RecommendationProvider>()
          .logEvent(eventType: 'detail-page-view', productIds: ['product_${widget.item.store.id}_${widget.item.product.id}']);
    });
  }

  Future<void> _add({bool buy = false}) async {
    setState(() => _busy = true);
    final ok = await addToBag(context, widget.item.product, widget.item.store, qty: _qty, toast: !buy);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && buy) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Checkout(storeId: widget.item.store.id ?? '')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final p = widget.item.product;
    final s = widget.item.store;
    final off = (p.discount ?? 0) > 0;
    final fav = context.watch<Wishlist>().ids.contains(p.id);
    final maxQty = p.quantity.clamp(1, 12);
    final delivery = (s.deliveryOptions ?? []).isEmpty || s.deliveryOptions!.any((o) => o.toLowerCase().contains('delivery'));
    final pickup = (s.deliveryOptions ?? []).isEmpty || s.deliveryOptions!.any((o) => o.toLowerCase().contains('pickup'));
    final km = Here.i.km(s);
    final also = s.products.where((x) => x.id != p.id && x.isAvailable).take(6).toList();

    return Scaffold(
      backgroundColor: c.surface,
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Stack(children: [
              Container(
                height: 420,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: c.isDark
                        ? [const Color(0xFF1B1A3A), const Color(0xFF14141D)]
                        : [const Color(0xFFC9D8EE), const Color(0xFFE6E2F5)],
                  ),
                ),
                child: Hero(tag: 'p_${p.id}', child: ZPhoto(p.imageUrl)),
              ),
              if (!p.inStock)
                Positioned(
                  left: 20,
                  top: MediaQuery.of(context).padding.top + 60,
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.inverse, borderRadius: BorderRadius.circular(15)),
                    child: Text('Sold out', style: ZT.labelM.copyWith(color: c.textInverse)),
                  ),
                ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  child: Row(children: [
                    ZCircle(LucideIcons.chevronLeft, onTap: () => Navigator.pop(context)),
                    const Spacer(),
                    ZCircle(LucideIcons.heart, color: fav ? ZC.secondary : null, onTap: () => Wishlist.i.toggle(p.id)),
                    const SizedBox(width: 10),
                    ZCircle(LucideIcons.share2,
                        onTap: () => Share.share('${p.name} · ${rs(p.effectivePrice)} at ${s.name} on ZING')),
                  ]),
                ),
              ),
            ]),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -32),
              child: Container(
                decoration: BoxDecoration(
                    color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 140),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ZTap(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Store(store: s))),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(16)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: ZC.primary, shape: BoxShape.circle),
                          child: Text(initials(s.name), style: ZT.micro.copyWith(color: Colors.white)),
                        ),
                        const SizedBox(width: 8),
                        Text(s.name, style: ZT.labelS.copyWith(color: c.text)),
                        const SizedBox(width: 4),
                        Icon(LucideIcons.chevronRight, size: 14, color: c.text2),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(p.name, style: ZT.titleL.copyWith(color: c.text)),
                  if ((p.rating ?? 0) > 0) ...[const SizedBox(height: 6), ZRating(p.rating)],
                  const SizedBox(height: 14),
                  Row(children: [
                    Text(rs(p.effectivePrice), style: ZT.priceL.copyWith(color: c.text)),
                    if (off && p.inStock) ...[
                      const SizedBox(width: 10),
                      Text(rs(p.price),
                          style: ZT.bodyL.copyWith(color: c.text3, decoration: TextDecoration.lineThrough)),
                      const SizedBox(width: 10),
                      Container(
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: ZC.secondary, borderRadius: BorderRadius.circular(13)),
                        child: Text('-${p.discount!.round()}%', style: ZT.labelS.copyWith(color: Colors.white)),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(p.inStock ? LucideIcons.circleCheck : LucideIcons.circleX,
                        size: 18, color: p.inStock ? c.success : c.error),
                    const SizedBox(width: 8),
                    Text(
                      p.inStock
                          ? (p.lowStock ? 'Only ${p.quantity} left' : 'In stock · ${p.quantity} left')
                          : 'Out of stock right now',
                      style: ZT.labelM.copyWith(color: p.inStock ? (p.lowStock ? c.warning : c.success) : c.error),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(24)),
                    child: Column(children: [
                      _optRow(context, LucideIcons.truck, 'Home delivery',
                          'Delivered by the store · ${rs(s.deliveryCost ?? 0)}', delivery ? 'Available' : 'Not offered', delivery),
                      _optRow(context, LucideIcons.store, 'Store pickup',
                          km == null ? 'Collect from the shop' : '${kmLabel(km)} away', pickup ? 'Free' : 'Not offered', pickup),
                    ]),
                  ),
                  if (p.inStock) ...[
                    const SizedBox(height: 18),
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Quantity', style: ZT.titleS.copyWith(color: c.text)),
                          Text('Max $maxQty per order', style: ZT.bodyS.copyWith(color: c.text3, fontSize: 12)),
                        ]),
                      ),
                      QtyStepper(
                        value: _qty,
                        onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
                        onPlus: _qty < maxQty ? () => setState(() => _qty++) : null,
                      ),
                    ]),
                  ],
                  if ((p.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('Description', style: ZT.titleS.copyWith(color: c.text)),
                    const SizedBox(height: 8),
                    Text(p.description!,
                        maxLines: _more ? null : 3,
                        overflow: _more ? null : TextOverflow.ellipsis,
                        style: ZT.bodyM.copyWith(color: c.text2)),
                    if (p.description!.length > 120)
                      ZLink(_more ? 'Show less' : 'Read more', onTap: () => setState(() => _more = !_more)),
                  ],
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(24)),
                    child: Row(children: [
                      ZPhoto(s.imageUrl, width: 52, height: 52, radius: 16, icon: LucideIcons.store),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Sold by', style: ZT.caption.copyWith(color: c.text3)),
                          Text(s.name, style: ZT.titleS.copyWith(color: c.text)),
                          Row(children: [
                            ZRating(s.ratingAvg, size: 12),
                            Flexible(
                              child: Text(
                                [if (km != null) kmLabel(km), (s.openStatus()?.isOpen ?? true) ? 'Open' : 'Closed']
                                    .map((e) => ' · $e')
                                    .join(),
                                maxLines: 1,
                                style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12),
                              ),
                            ),
                          ]),
                        ]),
                      ),
                      ZButton('Visit',
                          kind: ZBtnKind.dark,
                          small: true,
                          expand: false,
                          onPressed: () =>
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Store(store: s)))),
                    ]),
                  ),
                  if (also.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('More from ${s.name}', style: ZT.titleM.copyWith(color: c.text)),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 300,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: also.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, i) => ProductCard(
                          item: ShopItem(also[i], s),
                          width: 160,
                          onTap: () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute(builder: (_) => V2Product(item: ShopItem(also[i], s)))),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ]),
        ZActionBar(
          child: p.inStock
              ? Row(children: [
                  Expanded(
                    child: ZButton('Add to bag',
                        kind: ZBtnKind.soft, icon: LucideIcons.shoppingBag, loading: _busy, onPressed: () => _add()),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: ZButton('Buy now', onPressed: _busy ? null : () => _add(buy: true))),
                ])
              : Row(children: [
                  ZCircle(LucideIcons.heart,
                      size: 52,
                      bg: c.surface2,
                      shadow: false,
                      color: fav ? ZC.secondary : null,
                      onTap: () => Wishlist.i.toggle(p.id)),
                  const SizedBox(width: 10),
                  const Expanded(child: ZButton('Out of stock', kind: ZBtnKind.muted, onPressed: null)),
                ]),
        ),
      ]),
    );
  }

  Widget _optRow(BuildContext context, IconData i, String t, String sub, String tag, bool ok) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Row(children: [
        ZIconTile(i, size: 40, radius: 14, bg: c.surface, fg: c.textBrand),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: ZT.labelL.copyWith(color: c.text)),
            Text(sub, style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12)),
          ]),
        ),
        ZPill(tag, tone: ok ? ZTone.success : ZTone.neutral, dot: false),
      ]),
    );
  }
}

/// − 1 + stepper (dark plus, white minus).
class QtyStepper extends StatelessWidget {
  const QtyStepper({super.key, required this.value, this.onMinus, this.onPlus, this.small = false});
  final int value;
  final VoidCallback? onMinus, onPlus;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final d = small ? 30.0 : 36.0;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(d)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ZCircle(LucideIcons.minus, size: d, iconSize: 16, shadow: false, bg: c.surface, onTap: onMinus,
            color: onMinus == null ? c.text3 : c.text),
        SizedBox(
          width: small ? 28 : 40,
          child: Text('$value', textAlign: TextAlign.center, style: ZT.labelL.copyWith(color: c.text)),
        ),
        ZCircle(LucideIcons.plus, size: d, iconSize: 16, shadow: false, bg: c.inverse, color: c.textInverse, onTap: onPlus),
      ]),
    );
  }
}
