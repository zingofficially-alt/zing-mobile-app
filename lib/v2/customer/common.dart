// Shared customer pieces: product and store cards, location, catalog helpers.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zing/Cart/CartProvider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import '../routes.dart';

/// A product together with the store that sells it.
class ShopItem {
  const ShopItem(this.product, this.store);
  final Product product;
  final Store store;
}

/// Categories shown on Home / Explore (same list as the store set-up form).
const kCategories = <(String, IconData)>[
  ('Electronics', LucideIcons.laptop),
  ('Clothing', LucideIcons.shirt),
  ('Food', LucideIcons.utensils),
  ('Sports', LucideIcons.dumbbell),
  ('Beauty', LucideIcons.sprayCan),
  ('Education', LucideIcons.graduationCap),
  ('Electrical', LucideIcons.plugZap),
  ('Kids', LucideIcons.baby),
];

IconData categoryIcon(String c) =>
    kCategories.firstWhere((e) => e.$1.toLowerCase() == c.toLowerCase(), orElse: () => ('', LucideIcons.store)).$2;

// ------------------------------------------------------------------ location

/// The phone's last known position, shared by every customer screen.
class Here extends ChangeNotifier {
  Here._();
  static final Here i = Here._();
  Position? pos;
  bool _asked = false;

  Future<void> ensure() async {
    if (_asked) return;
    _asked = true;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      pos = await Geolocator.getLastKnownPosition();
      notifyListeners();
      pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 8)));
      notifyListeners();
    } catch (_) {}
  }

  /// Distance to [s] in km, or null without a location.
  double? km(Store s) {
    final p = pos;
    if (p == null || (s.location.latitude == 0 && s.location.longitude == 0)) return null;
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(s.location.latitude - p.latitude), dLon = rad(s.location.longitude - p.longitude);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(p.latitude)) * math.cos(rad(s.location.latitude)) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}

String kmLabel(double? km) => km == null ? '' : '${km < 10 ? km.toStringAsFixed(1) : km.round()} km';

// ------------------------------------------------------------------- catalog

List<ShopItem> allItems(BuildContext context, {bool listen = true}) {
  final stores = listen ? context.watch<StoreProvider>().activeStores : context.read<StoreProvider>().activeStores;
  return [
    for (final s in stores)
      for (final p in s.products)
        if (p.isAvailable) ShopItem(p, s),
  ];
}

/// Store open status as a pill ("Open now", "Closes 9 PM", "Closed").
ZPill openPill(Store s, {bool solid = false}) {
  final st = s.openStatus();
  if (st == null) return ZPill('Open now', tone: ZTone.success, solidBg: solid);
  if (!st.isOpen) return ZPill('Closed', tone: ZTone.error, solidBg: solid);
  final m = RegExp(r'closes (.+)$').firstMatch(st.label);
  if (m != null) {
    // within the last hour before closing show "Closes 9 PM"
    final now = TimeOfDay.now();
    final close = m.group(1)!;
    final t = RegExp(r'(\d+):(\d+) (AM|PM)').firstMatch(close);
    if (t != null) {
      var h = int.parse(t.group(1)!) % 12 + (t.group(3) == 'PM' ? 12 : 0);
      final mins = h * 60 + int.parse(t.group(2)!) - (now.hour * 60 + now.minute);
      if (mins > 0 && mins <= 90) {
        h = int.parse(t.group(1)!);
        final mm = t.group(2) == '00' ? '' : ':${t.group(2)}';
        return ZPill('Closes $h$mm ${t.group(3)}', tone: ZTone.warning, solidBg: solid);
      }
    }
  }
  return ZPill('Open now', tone: ZTone.success, solidBg: solid);
}

String storeRatingCount(Store s) => compactCount(s.ratingCount ?? s.ratings.length);

/// Products the user hearted. Kept on this phone only (there is no product
/// wishlist table yet; see the missing-logic write-up).
class Wishlist extends ChangeNotifier {
  Wishlist._();
  static final Wishlist i = Wishlist._();
  Set<String> ids = {};
  bool _loaded = false;
  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    ids = (p.getStringList('v2_wishlist') ?? []).toSet();
    notifyListeners();
  }

  Future<void> toggle(String id) async {
    ids.contains(id) ? ids.remove(id) : ids.add(id);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('v2_wishlist', ids.toList());
  }
}

// ------------------------------------------------------------ cart helpers

/// Adds a product to the bag. Guests are sent to sign in.
Future<bool> addToBag(BuildContext context, Product p, Store s, {int qty = 1, bool toast = true}) async {
  final user = context.read<CustomUserProvider>().user;
  if (user == null) {
    Navigator.of(context).pushNamed(V2Routes.signIn);
    return false;
  }
  if (!p.inStock) {
    zToast(context, '${p.name} is out of stock', error: true);
    return false;
  }
  final cart = context.read<CartProvider>();
  cart.setUserId(user.id);
  await cart.addItem(
      CartItem(id: p.id, name: p.name, price: p.effectivePrice, imageUrl: p.imageUrl, storeId: s.id, quantity: qty),
      context);
  if (toast && context.mounted) {
    zToast(context, 'Added to your bag', action: 'View bag', onAction: () => BagTabRequest.i.open());
  }
  return true;
}

/// Lets any screen ask the customer shell to switch to a tab.
class BagTabRequest extends ChangeNotifier {
  BagTabRequest._();
  static final BagTabRequest i = BagTabRequest._();
  int tab = -1;
  void open([int t = 2]) {
    tab = t;
    notifyListeners();
  }
}

// --------------------------------------------------------------- product card

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.item, this.width = 168, this.onTap, this.badge});
  final ShopItem item;
  final double width;
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final p = item.product;
    final mh = width * 1.08;
    final off = (p.discount ?? 0) > 0;
    final b = badge ?? (off ? '-${p.discount!.round()}%' : null);
    final soldOut = !p.inStock;
    final fav = context.watch<Wishlist>().ids.contains(p.id);
    return ZTap(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: width,
            height: mh,
            child: Stack(children: [
              Positioned.fill(child: ZPhoto(p.imageUrl, radius: 24)),
              Positioned(
                right: 10,
                top: 10,
                child: ZCircle(LucideIcons.heart,
                    size: 34,
                    iconSize: 16,
                    shadow: false,
                    color: fav ? ZC.secondary : null,
                    tooltip: 'Save',
                    onTap: () => Wishlist.i.toggle(p.id)),
              ),
              if (b != null)
                Positioned(
                  left: 10,
                  top: 10,
                  child: _Badge(b),
                ),
              if (soldOut)
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: Container(
                    height: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.inverse, borderRadius: BorderRadius.circular(13)),
                    child: Text('Sold out', style: ZT.labelS.copyWith(color: c.textInverse)),
                  ),
                ),
              Positioned(
                right: 10,
                bottom: 10,
                child: ZTap(
                  onTap: soldOut ? null : () => addToBag(context, p, item.store),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: soldOut ? c.surface2 : c.inverse, shape: BoxShape.circle),
                    child: Icon(LucideIcons.plus, size: 18, color: soldOut ? c.text3 : c.textInverse),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.store.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.caption.copyWith(color: c.text3)),
              const SizedBox(height: 3),
              Text(p.name,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: c.text)),
              const SizedBox(height: 3),
              Row(children: [
                Flexible(child: Text(rs(p.effectivePrice), style: ZT.priceS.copyWith(color: c.text))),
                if (off) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(rs(p.price),
                        maxLines: 1,
                        style: ZT.bodyS.copyWith(color: c.text3, decoration: TextDecoration.lineThrough)),
                  ),
                ],
              ]),
              if ((p.rating ?? 0) > 0) ...[
                const SizedBox(height: 3),
                ZRating(p.rating, size: 12),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final hot = text == 'HOT';
    final isNew = text == 'NEW';
    final rank = text.startsWith('#');
    final bg = hot ? ZC.secondary : (isNew ? ZC.accent : (rank ? c.inverse : ZC.primary));
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(13)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (hot) ...[const Icon(LucideIcons.flame, size: 12, color: Colors.white), const SizedBox(width: 4)],
        Text(text, style: ZT.labelS.copyWith(color: rank ? c.textInverse : Colors.white)),
      ]),
    );
  }
}

/// Two-column grid of product cards.
class ProductGrid extends StatelessWidget {
  const ProductGrid({super.key, required this.items, required this.onOpen, this.padding = 20});
  final List<ShopItem> items;
  final void Function(ShopItem) onOpen;
  final double padding;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - padding * 2 - 17) / 2;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: padding),
        child: Wrap(spacing: 17, runSpacing: 22, children: [
          for (final it in items) ProductCard(item: it, width: w, onTap: () => onOpen(it)),
        ]),
      );
    });
  }
}

// ----------------------------------------------------------------- store card

/// Photo-first store card with a frosted info panel.
class StoreCard extends StatelessWidget {
  const StoreCard({super.key, required this.store, this.width = 280, this.height = 200, this.onTap});
  final Store store;
  final double width, height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final users = context.watch<CustomUserProvider>();
    final fav = users.isFavoriteStore(store.id ?? '');
    final km = Here.i.km(store);
    return ZTap(
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(children: [
            Positioned.fill(child: ZPhoto(store.imageUrl, icon: LucideIcons.store)),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black.withValues(alpha: 0), const Color(0xFF080519).withValues(alpha: 0.78)],
                  ),
                ),
              ),
            ),
            Positioned(left: 14, top: 14, child: openPill(store, solid: true)),
            Positioned(
              right: 14,
              top: 14,
              child: ZCircle(LucideIcons.heart,
                  size: 34,
                  iconSize: 16,
                  glass: true,
                  color: fav ? ZC.secondary : null,
                  onTap: () => toggleFavourite(context, store)),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: Text(initials(store.name), style: ZT.labelL.copyWith(color: ZC.primary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(store.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZT.titleS.copyWith(color: Colors.white)),
                        const SizedBox(height: 3),
                        Row(children: [
                          ZRating(store.ratingAvg, color: Colors.white),
                          Flexible(
                            child: Text(
                              '  ·  ${[if (km != null) kmLabel(km), store.category].join('  ·  ')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ZT.bodyS.copyWith(color: ZC.of(context).heroTextMuted),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// List row: photo, name, category · distance, rating + open status, heart.
class StoreRow extends StatelessWidget {
  const StoreRow({super.key, required this.store, this.onTap, this.line});
  final Store store;
  final VoidCallback? onTap;
  final String? line;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fav = context.watch<CustomUserProvider>().isFavoriteStore(store.id ?? '');
    final km = Here.i.km(store);
    return ZTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [
          ZPhoto(store.imageUrl, width: 76, height: 76, radius: 18, icon: LucideIcons.store),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(store.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.titleS.copyWith(color: c.text)),
              const SizedBox(height: 4),
              Text(line ?? [store.category, if (km != null) kmLabel(km)].join(' · '),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
              const SizedBox(height: 6),
              Row(children: [
                ZRating(store.ratingAvg, count: store.ratingCount ?? store.ratings.length),
                const SizedBox(width: 8),
                Flexible(child: openPill(store)),
              ]),
            ]),
          ),
          ZCircle(LucideIcons.heart,
              size: 38,
              iconSize: 18,
              shadow: false,
              bg: c.surface2,
              color: fav ? ZC.secondary : null,
              tooltip: fav ? 'Remove from favourites' : 'Save shop',
              onTap: () => toggleFavourite(context, store)),
        ]),
      ),
    );
  }
}

void toggleFavourite(BuildContext context, Store s) {
  final users = context.read<CustomUserProvider>();
  if (users.user == null) {
    Navigator.of(context).pushNamed(V2Routes.signIn);
    return;
  }
  final id = s.id ?? '';
  if (users.isFavoriteStore(id)) {
    users.removeFavoriteStore(id);
  } else {
    users.addFavoriteStore(id);
    zToast(context, 'Saved ${s.name} to favourites');
  }
}

/// Guest prompt used on Bag / Orders / Profile for signed-out users.
class GuestPrompt extends StatelessWidget {
  const GuestPrompt({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;
  @override
  Widget build(BuildContext context) => Column(children: [
        ZEmpty(icon: icon, title: title, body: body),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(children: [
            ZButton('Sign in', arrow: true, onPressed: () => Navigator.of(context).pushNamed(V2Routes.signIn)),
            const SizedBox(height: 10),
            ZButton('Create an account',
                kind: ZBtnKind.muted, onPressed: () => Navigator.of(context).pushNamed(V2Routes.signUp)),
          ]),
        ),
      ]);
}

/// Short "Today, 10:24" / "12 Dec" style date.
String shortDate(DateTime d, {bool time = true}) {
  final now = DateTime.now();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hh = d.hour.toString().padLeft(2, '0'), mm = d.minute.toString().padLeft(2, '0');
  final same = d.year == now.year && d.month == now.month && d.day == now.day;
  final y = now.subtract(const Duration(days: 1));
  final yest = d.year == y.year && d.month == y.month && d.day == y.day;
  final day = same ? 'Today' : (yest ? 'Yesterday' : '${d.day} ${months[d.month - 1]}');
  return time ? '$day, $hh:$mm' : day;
}

String orderCode(String id) => '#ZG-${id.replaceAll('-', '').substring(0, 5).toUpperCase()}';
