// Customer v2 · Bag & Checkout: bag (normal / edit / empty / guest),
// checkout (delivery / pickup / confirm) and order placed.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/Cart/CartProvider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import 'common.dart';
import 'product.dart';
import 'store.dart';

/// Bag lines grouped by shop.
class BagGroup {
  BagGroup(this.store, this.items);
  final Store? store;
  final List<CartItem> items;
  double get subtotal => items.fold(0, (s, i) => s + i.totalPrice);
  int get units => items.fold(0, (s, i) => s + i.quantity);
  bool get offersDelivery =>
      store == null ||
      (store!.deliveryOptions ?? []).isEmpty ||
      store!.deliveryOptions!.any((o) => o.toLowerCase().contains('delivery'));
  bool get offersPickup =>
      store == null ||
      (store!.deliveryOptions ?? []).isEmpty ||
      store!.deliveryOptions!.any((o) => o.toLowerCase().contains('pickup'));
  double get deliveryFee => store?.deliveryCost ?? 0;
}

List<BagGroup> bagGroups(BuildContext context, {String? only}) {
  final cart = context.watch<CartProvider>();
  final stores = context.watch<StoreProvider>().stores;
  final by = <String, List<CartItem>>{};
  for (final i in cart.items) {
    final k = i.storeId ?? '';
    if (only != null && k != only) continue;
    by.putIfAbsent(k, () => []).add(i);
  }
  return [
    for (final e in by.entries)
      BagGroup(stores.cast<Store?>().firstWhere((s) => s!.id == e.key, orElse: () => null), e.value),
  ];
}

// ========================================================================== bag

class V2Bag extends StatefulWidget {
  const V2Bag({super.key});
  @override
  State<V2Bag> createState() => _V2BagState();
}

class _V2BagState extends State<V2Bag> {
  bool _edit = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final u = context.read<CustomUserProvider>().user;
      if (u != null) {
        final cart = context.read<CartProvider>();
        cart.setUserId(u.id);
        cart.loadCart(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final user = context.watch<CustomUserProvider>().user;
    final groups = bagGroups(context);
    final units = groups.fold<int>(0, (s, g) => s + g.units);
    final total = groups.fold<double>(0, (s, g) => s + g.subtotal);
    final cart = context.read<CartProvider>();

    final hero = Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (units > 0)
              Text('$units ITEM${units == 1 ? '' : 'S'} · ${groups.length} SHOP${groups.length == 1 ? '' : 'S'}',
                  style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Text('Your bag', style: ZT.displayXL.copyWith(color: Colors.white)),
          ]),
        ),
        if (units > 0)
          ZButton(_edit ? 'Done' : 'Edit',
              kind: ZBtnKind.glass, small: true, expand: false, onPressed: () => setState(() => _edit = !_edit)),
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
                title: 'Sign in to see your bag',
                body: 'Save items, check out from multiple shops and track every order in one place.',
                top: 8,
              ),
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

    if (groups.isEmpty) {
      return ZHeroScaffold(hero: hero, body: [
        ZEmpty(
          icon: LucideIcons.shoppingBag,
          title: 'Your bag is empty',
          body: 'Browse nearby shops and add something you like.',
          button: 'Start exploring',
          buttonIcon: LucideIcons.compass,
          onButton: () => BagTabRequest.i.open(1),
        ),
      ]);
    }

    final fees = groups.fold<double>(0, (s, g) => s + (g.offersDelivery ? g.deliveryFee : 0));
    return ZHeroScaffold(
      hero: hero,
      sheetPadding: const EdgeInsets.only(top: 8, bottom: 220),
      floating: Positioned(
        left: 16,
        right: 16,
        bottom: 104 + MediaQuery.of(context).padding.bottom,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(32), boxShadow: ZShadow.float(context)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Total', style: ZT.caption.copyWith(color: c.text2)),
                Text(rs(total), style: ZT.priceM.copyWith(color: c.text)),
              ]),
            ),
            ZButton('Checkout',
                arrow: true,
                expand: false,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2Checkout()))),
          ]),
        ),
      ),
      body: [
        for (final g in groups)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: ZCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Column(children: [
                ZTap(
                  onTap: g.store == null
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Store(store: g.store!))),
                  child: Row(children: [
                    ZPhoto(g.store?.imageUrl, width: 34, height: 34, radius: 10, icon: LucideIcons.store),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(g.store?.name ?? 'Shop', style: ZT.labelL.copyWith(color: c.text)),
                        Text(
                          g.offersDelivery ? 'Home delivery · ${rs(g.deliveryFee)}' : 'Pickup only',
                          style: ZT.bodyS.copyWith(color: g.offersDelivery ? c.text2 : c.warning, fontSize: 12),
                        ),
                      ]),
                    ),
                    Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
                  ]),
                ),
                const SizedBox(height: 10),
                const ZDivider(),
                for (final it in g.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      ZTap(
                        onTap: () {
                          final p = g.store?.products.where((x) => x.id == it.id).firstOrNull;
                          if (p != null && g.store != null) {
                            Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => V2Product(item: ShopItem(p, g.store!))));
                          }
                        },
                        child: ZPhoto(it.imageUrl, width: 58, height: 58, radius: 16),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: c.text)),
                          if (_edit && it.quantity > 1)
                            Text('Qty ${it.quantity}', style: ZT.bodyS.copyWith(color: c.text2)),
                          Text(rs(it.totalPrice), style: ZT.priceS.copyWith(color: c.text, fontSize: 15)),
                        ]),
                      ),
                      if (_edit)
                        ZCircle(LucideIcons.trash2,
                            size: 36, bg: c.errorSoft, color: c.error, shadow: false, onTap: () => cart.removeItem(it, context))
                      else
                        _VStepper(
                          value: it.quantity,
                          onPlus: () {
                            final max = g.store?.products.where((x) => x.id == it.id).firstOrNull?.quantity ?? 99;
                            if (it.quantity >= max.clamp(1, 12)) {
                              zToast(context, 'That\u2019s all the shop has', error: true);
                              return;
                            }
                            cart.updateItemQuantity(it, it.quantity + 1, context);
                          },
                          onMinus: () => it.quantity > 1
                              ? cart.updateItemQuantity(it, it.quantity - 1, context)
                              : cart.removeItem(it, context),
                        ),
                    ]),
                  ),
              ]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(20)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(LucideIcons.info, size: 18, color: c.textBrand),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Delivery fees are set by each shop. Choose delivery or pickup at checkout.',
                    style: ZT.bodyS.copyWith(color: c.text)),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 14, 32, 0),
          child: Column(children: [
            ZKV('Subtotal', rs(total)),
            ZKV('Delivery (if chosen)', fees > 0 ? 'up to ${rs(fees)}' : 'Free'),
          ]),
        ),
      ],
    );
  }
}

class _VStepper extends StatelessWidget {
  const _VStepper({required this.value, required this.onPlus, required this.onMinus});
  final int value;
  final VoidCallback onPlus, onMinus;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        ZCircle(LucideIcons.plus, size: 28, iconSize: 14, shadow: false, onTap: onPlus),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text('$value', style: ZT.labelL.copyWith(color: c.text)),
        ),
        ZCircle(value > 1 ? LucideIcons.minus : LucideIcons.trash2,
            size: 28, iconSize: 14, shadow: false, color: value > 1 ? null : c.error, onTap: onMinus),
      ]),
    );
  }
}

// ===================================================================== checkout

class V2Checkout extends StatefulWidget {
  const V2Checkout({super.key, this.storeId});

  /// Check out only this shop's items (Buy now); null = the whole bag.
  final String? storeId;
  @override
  State<V2Checkout> createState() => _V2CheckoutState();
}

class _V2CheckoutState extends State<V2Checkout> {
  bool _delivery = true;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final user = context.watch<CustomUserProvider>().user;
    final groups = bagGroups(context, only: widget.storeId);
    final units = groups.fold<int>(0, (s, g) => s + g.units);
    final pickupOnly = groups.where((g) => !g.offersDelivery).toList();
    final deliveryOnly = groups.where((g) => !g.offersPickup).toList();
    double fee(BagGroup g) => (_delivery && g.offersDelivery) ? g.deliveryFee : 0;
    final total = groups.fold<double>(0, (s, g) => s + g.subtotal + fee(g));
    final address = (user?.address ?? '').trim();

    return ZPlainScaffold(
      floating: ZActionBar(
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Total', style: ZT.caption.copyWith(color: c.text2)),
              Text(rs(total), style: ZT.priceM.copyWith(color: c.text)),
            ]),
          ),
          ZButton('Place order', arrow: true, expand: false, loading: _busy, onPressed: groups.isEmpty ? null : () => _confirm(groups)),
        ]),
      ),
      child: ListView(padding: const EdgeInsets.only(bottom: 140), children: [
        ZTopBar(
            over: '$units item${units == 1 ? '' : 's'} · ${groups.length} shop${groups.length == 1 ? '' : 's'}',
            title: 'Checkout'),
        const ZSection('How do you want it?', top: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Expanded(
              child: _Method(
                icon: LucideIcons.store,
                title: 'Store pickup',
                sub: 'Free · ready in ~30 min',
                on: !_delivery,
                onTap: () => setState(() => _delivery = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Method(
                icon: LucideIcons.truck,
                title: 'Home delivery',
                sub: 'Fee set by each shop',
                on: _delivery,
                onTap: () => setState(() => _delivery = true),
              ),
            ),
          ]),
        ),
        if (_delivery) ...[
          const ZSection('Delivery address'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZCard(
              radius: 24,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                const ZIconTile(LucideIcons.mapPin, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Home', style: ZT.labelL.copyWith(color: c.text)),
                    Text(address.isEmpty ? 'Add the address we deliver to' : address,
                        style: ZT.bodyS.copyWith(color: address.isEmpty ? c.error : c.text2)),
                  ]),
                ),
                ZButton(address.isEmpty ? 'Add' : 'Change',
                    kind: ZBtnKind.muted, small: true, expand: false, onPressed: _editAddress),
              ]),
            ),
          ),
          if (pickupOnly.isNotEmpty)
            _note(context, LucideIcons.store, ZTone.warning,
                '${pickupOnly.map((g) => g.store?.name ?? 'A shop').join(', ')} offer${pickupOnly.length == 1 ? 's' : ''} pickup only. Those orders will be pickup.'),
        ] else ...[
          _note(context, LucideIcons.store, ZTone.success,
              'Pick up from each shop. Ready in about 30 minutes. Show your order number at the counter.'),
          if (deliveryOnly.isNotEmpty)
            _note(context, LucideIcons.truck, ZTone.warning,
                '${deliveryOnly.map((g) => g.store?.name ?? 'A shop').join(', ')} deliver${deliveryOnly.length == 1 ? 's' : ''} only. Those orders will be delivered.'),
        ],
        ZSection('Your order · ${groups.length} shop${groups.length == 1 ? '' : 's'}'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ZCard(
            child: Column(children: [
              for (final (gi, g) in groups.indexed) ...[
                if (gi > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: ZDivider()),
                Row(children: [
                  ZPhoto(g.store?.imageUrl, width: 34, height: 34, radius: 10, icon: LucideIcons.store),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(g.store?.name ?? 'Shop', style: ZT.labelL.copyWith(color: c.text)),
                      Text(
                        (_delivery && g.offersDelivery) || !g.offersPickup
                            ? 'Home delivery · ${rs(g.deliveryFee)}'
                            : 'Store pickup · Free',
                        style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 8),
                for (final it in g.items)
                  Padding(
                    padding: const EdgeInsets.only(left: 44, top: 6),
                    child: Row(children: [
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: it.name, style: ZT.bodyM.copyWith(color: c.text2)),
                          TextSpan(text: '  ×${it.quantity}', style: ZT.bodyS.copyWith(color: c.text3)),
                        ]), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      Text(rs(it.totalPrice), style: ZT.labelM.copyWith(color: c.text)),
                    ]),
                  ),
              ],
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 16, 32, 0),
          child: Column(children: [
            ZKV('Subtotal', rs(groups.fold<double>(0, (s, g) => s + g.subtotal))),
            ZKV('Delivery', rs(groups.fold<double>(0, (s, g) => s + fee(g)))),
            ZKV('Payment', 'Cash on delivery / at pickup'),
          ]),
        ),
      ]),
    );
  }

  Widget _note(BuildContext context, IconData i, ZTone tone, String text) {
    final (bg, fg) = ZPill.colors(context, tone);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ZT.bodyS.copyWith(color: ZC.of(context).text))),
        ]),
      ),
    );
  }

  Future<void> _editAddress() async {
    final users = context.read<CustomUserProvider>();
    final u = users.user;
    if (u == null) return;
    final ctrl = TextEditingController(text: u.address);
    final ok = await showZSheet<bool>(context, title: 'Delivery address', builder: (ctx) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ZField(label: 'Address', controller: ctrl, icon: LucideIcons.mapPin, maxLines: 3),
        const SizedBox(height: 16),
        ZButton('Save address', onPressed: () => Navigator.pop(ctx, true)),
      ]);
    });
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      u.address = ctrl.text.trim();
      await users.saveUserDetails(u);
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirm(List<BagGroup> groups) async {
    final user = context.read<CustomUserProvider>().user;
    if (user == null) return;
    if (_delivery && groups.any((g) => g.offersDelivery) && user.address.trim().isEmpty) {
      zToast(context, 'Add a delivery address first', error: true);
      return _editAddress();
    }
    final n = groups.length;
    final names = groups.map((g) => g.store?.name ?? 'Shop').toList();
    final go = await showZDialog<bool>(context,
        icon: LucideIcons.shoppingBag,
        tone: ZTone.brand,
        title: n == 1 ? 'Place your order?' : 'Place $n orders?',
        body: n == 1
            ? '${names.first} will get your order. You can cancel while it\u2019s pending.'
            : '${names.take(n - 1).join(', ')} and ${names.last} will each get their own order. You can cancel while it\u2019s pending.',
        actions: (ctx) => [
              ZButton(n == 1 ? 'Place order' : 'Place orders', onPressed: () => Navigator.pop(ctx, true)),
              ZButton('Go back', kind: ZBtnKind.muted, onPressed: () => Navigator.pop(ctx, false)),
            ]);
    if (go != true || !mounted) return;
    setState(() => _busy = true);
    final placed = <(String, String)>[];
    final failed = <String>[];
    final cart = context.read<CartProvider>();
    for (final g in groups) {
      final delivery = (_delivery && g.offersDelivery) || !g.offersPickup;
      try {
        final id = await Supabase.instance.client.rpc('place_order', params: {
          'p_store_id': g.store?.id ?? g.items.first.storeId,
          'p_items': [for (final i in g.items) {'product_id': i.id, 'quantity': i.quantity}],
          'p_delivery_method': delivery ? 'Home Delivery' : 'Store Pickup',
          'p_delivery_address': delivery ? user.address.trim() : null,
        });
        placed.add((g.store?.name ?? 'Shop', id.toString()));
        if (!mounted) return;
        for (final i in [...g.items]) {
          await cart.removeItem(i, context);
          if (!mounted) return;
        }
      } on PostgrestException catch (e) {
        failed.add('${g.store?.name ?? 'A shop'}: ${e.message}');
      } catch (e) {
        failed.add('${g.store?.name ?? 'A shop'}: ${friendlyError(e)}');
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    context.read<StoreProvider>().fetchStores();
    if (placed.isEmpty) {
      zToast(context, failed.join('\n'), error: true);
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => V2OrderPlaced(orders: placed, failed: failed)));
  }
}

class _Method extends StatelessWidget {
  const _Method({required this.icon, required this.title, required this.sub, required this.on, required this.onTap});
  final IconData icon;
  final String title, sub;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ZTap(
      onTap: onTap,
      child: Container(
        height: 104,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
        child: Stack(children: [
          if (on) const Positioned.fill(child: ZAurora(stars: false)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      color: on ? Colors.white.withValues(alpha: 0.2) : c.primarySoft,
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 18, color: on ? Colors.white : c.textBrand),
                ),
                const Spacer(),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: on ? Colors.white : null,
                    shape: BoxShape.circle,
                    border: on ? null : Border.all(color: c.borderStrong, width: 1.5),
                  ),
                  child: on ? const Icon(LucideIcons.check, size: 14, color: ZC.primary) : null,
                ),
              ]),
              const Spacer(),
              Text(title, style: ZT.labelL.copyWith(color: on ? Colors.white : c.text)),
              Text(sub, style: ZT.bodyS.copyWith(color: on ? c.heroTextMuted : c.text2, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ================================================================= order placed

class V2OrderPlaced extends StatelessWidget {
  const V2OrderPlaced({super.key, required this.orders, this.failed = const []});
  final List<(String, String)> orders;
  final List<String> failed;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Scaffold(
      backgroundColor: c.heroBg,
      body: Stack(children: [
        const Positioned.fill(child: ZAurora()),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              const SizedBox(height: 30),
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Center(
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                    child: const Icon(LucideIcons.check, size: 46, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(orders.length == 1 ? 'Order placed!' : 'Orders placed!',
                  style: ZT.displayL.copyWith(color: Colors.white)),
              const SizedBox(height: 8),
              Text(
                'The shop${orders.length == 1 ? ' has your order' : 's have your orders'}. We\u2019ll notify you when the status changes.',
                textAlign: TextAlign.center,
                style: ZT.bodyM.copyWith(color: c.heroTextMuted),
              ),
              const SizedBox(height: 28),
              for (final o in orders)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                  child: Row(children: [
                    const ZIconTile(LucideIcons.store, size: 44, bg: Colors.white, fg: ZC.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(o.$1, style: ZT.labelL.copyWith(color: Colors.white)),
                        Text('Order ${orderCode(o.$2)}', style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
                      ]),
                    ),
                    const ZPill('Pending', tone: ZTone.warning, solidBg: true),
                  ]),
                ),
              for (final f in failed)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: c.errorSoft, borderRadius: BorderRadius.circular(20)),
                  child: Text('Not placed · $f', style: ZT.bodyS.copyWith(color: c.error)),
                ),
              const Spacer(),
              ZButton('View my orders', kind: ZBtnKind.white, arrow: true, onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                BagTabRequest.i.open(3);
              }),
              const SizedBox(height: 10),
              ZButton('Continue shopping', kind: ZBtnKind.glass, onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                BagTabRequest.i.open(0);
              }),
            ]),
          ),
        ),
      ]),
    );
  }
}

