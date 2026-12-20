// Customer v2 · Home (signed in, guest and loading).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zing/Cart/CartProvider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/AdvertisementProvider.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/NotificationProvider.dart';
import 'package:zing/Service/OfferProvider.dart';
import 'package:zing/Service/RecommendationProvider.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import '../routes.dart';
import 'common.dart';
import 'profile.dart';
import 'explore.dart';
import 'inbox.dart';
import 'product.dart';
import 'store.dart';

class V2Home extends StatefulWidget {
  const V2Home({super.key});
  @override
  State<V2Home> createState() => _V2HomeState();
}

class _V2HomeState extends State<V2Home> {
  int _more = 0;
  final _offerPc = PageController(viewportFraction: 0.86);
  int _offer = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sp = context.read<StoreProvider>();
      if (sp.stores.isEmpty) sp.fetchStores();
      final rec = context.read<RecommendationProvider>();
      rec.logEvent(eventType: 'home-page-view');
      rec.fetchRecommendations(placement: RecommendationProvider.homeRecommended);
      Here.i.ensure();
    });
  }

  @override
  void dispose() {
    _offerPc.dispose();
    super.dispose();
  }

  void _openProduct(ShopItem it) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Product(item: it)));
  void _openStore(Store s) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Store(store: s)));

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  Future<void> _refresh() async {
    await Future.wait([
      context.read<StoreProvider>().fetchStores(),
      context.read<OfferProvider>().fetchOffers(),
      context.read<AdvertisementProvider>().fetchAdvertisements(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final user = context.watch<CustomUserProvider>().user;
    final sp = context.watch<StoreProvider>();
    context.watch<Here>();
    final loading = sp.isLoading && sp.stores.isEmpty;
    final stores = sp.activeStores;
    final items = allItems(context);
    final offers = context.watch<OfferProvider>().offers;
    final ads = context.watch<AdvertisementProvider>().advertisements;
    final unread = context.watch<NotificationProvider>().unreadCount;
    final bagCount = context.watch<CartProvider>().items.fold<int>(0, (s, i) => s + i.quantity);

    // Shops near you: open and nearest first (within 5 km when we know where you are).
    final near = [...stores]..sort((a, b) => (Here.i.km(a) ?? 1e9).compareTo(Here.i.km(b) ?? 1e9));
    final nearOpen = near.where((s) => s.openStatus()?.isOpen ?? true).where((s) {
      final k = Here.i.km(s);
      return k == null || k <= 5;
    }).toList();

    final rec = context.watch<RecommendationProvider>();
    final recIds = rec.resolveProducts(rec.getResults(RecommendationProvider.homeRecommended), stores).map((p) => p.id).toSet();
    final picked = recIds.isNotEmpty
        ? items.where((i) => recIds.contains(i.product.id)).toList()
        : ([...items]..sort((a, b) => (b.product.discount ?? 0).compareTo(a.product.discount ?? 0)));
    final topRated = [...items]..sort((a, b) => (b.product.rating ?? 0).compareTo(a.product.rating ?? 0));
    final recent = [...items]
      ..sort((a, b) => (b.product.createdAt ?? DateTime(2000)).compareTo(a.product.createdAt ?? DateTime(2000)));

    List<ShopItem> moreList() {
      switch (_more) {
        case 1:
          return [...items]..sort((a, b) => (Here.i.km(a.store) ?? 1e9).compareTo(Here.i.km(b.store) ?? 1e9));
        case 2:
          return items.where((i) => (i.product.discount ?? 0) > 0).toList();
        case 3:
          return topRated;
        case 4:
          return recent;
        default:
          return items;
      }
    }

    final address = (user?.address ?? '').trim();
    final hero = Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const ZLogo(size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => user == null
                  ? Navigator.of(context).pushNamed(V2Routes.signIn)
                  : Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2EditProfile())),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Deliver to', style: ZT.caption.copyWith(color: c.heroTextMuted)),
                Row(children: [
                  Flexible(
                    child: Text(address.isEmpty ? 'Set your address' : address,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: Colors.white)),
                  ),
                  const Icon(LucideIcons.chevronDown, size: 16, color: Colors.white),
                ]),
              ]),
            ),
          ),
          ZCircle(LucideIcons.bell,
              glass: true,
              dot: unread > 0,
              tooltip: 'Notifications',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => user == null ? const _SignInFirst() : const V2Notifications()))),
          const SizedBox(width: 10),
          ZCircle(LucideIcons.shoppingBag,
              glass: true,
              badge: bagCount > 0 ? '$bagCount' : null,
              tooltip: 'Bag',
              onTap: () => BagTabRequest.i.open(2)),
        ]),
        const SizedBox(height: 22),
        Text(
          user == null ? 'Welcome to ZING 👋' : '${_greeting()}, ${user.name.split(' ').first} 👋',
          style: ZT.bodyL.copyWith(color: c.heroTextMuted),
        ),
        const SizedBox(height: 4),
        Text('Find it in shops near you.', style: ZT.displayXL.copyWith(color: Colors.white)),
        const SizedBox(height: 18),
        ZSearchBar(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2Search()))),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in trendingSearches(items).take(4))
            ZChip(t,
                glass: true,
                icon: LucideIcons.trendingUp,
                height: 34,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Search(initial: t)))),
        ]),
      ]),
    );

    final body = <Widget>[];
    if (loading) {
      body.addAll(_loadingBody());
    } else {
      if (offers.isNotEmpty) {
        body.add(const SizedBox(height: 12));
        body.add(SizedBox(
          height: 170,
          child: PageView.builder(
            controller: _offerPc,
            padEnds: false,
            itemCount: offers.length,
            onPageChanged: (i) => setState(() => _offer = i),
            itemBuilder: (_, i) => Padding(
              padding: EdgeInsets.only(left: i == 0 ? 20 : 6, right: 6),
              child: _OfferCard(text: offers[i].text, image: offers[i].imageUrl),
            ),
          ),
        ));
        body.add(Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < offers.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _offer ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                    color: i == _offer ? c.text : c.surface3, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ));
      }
      body.add(ZSection('Shop by category',
          onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2Explore()))));
      body.add(_CategoryGrid(onTap: (cat) => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => V2Results(query: '', category: cat)))));

      if (nearOpen.isNotEmpty) {
        body.add(ZSection('Shops near you',
            sub: Here.i.pos == null ? 'Open now' : 'Open now within 5 km of you',
            onAction: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const V2Results(query: '', shops: true)))));
        body.add(SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: nearOpen.length.clamp(0, 10),
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => StoreCard(store: nearOpen[i], onTap: () => _openStore(nearOpen[i])),
          ),
        ));
      }
      if (picked.isNotEmpty) {
        body.add(ZSection(user == null ? 'Popular picks' : 'Picked for you',
            sub: user == null ? 'Loved by shoppers near you' : 'Based on shops and items you viewed',
            onAction: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => V2ProductList(title: 'Picked for you', items: picked)))));
        body.add(_HScroll(items: picked.take(10).toList(), onOpen: _openProduct));
      }
      if (ads.isNotEmpty) {
        body.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
          child: _AdCard(ad: ads.first),
        ));
      }
      if (topRated.isNotEmpty) {
        body.add(const ZSection('Trending now', sub: 'Top rated on ZING this week'));
        body.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            for (final (i, it) in topRated.take(4).indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              _TrendRow(rank: i + 1, item: it, onTap: () => _openProduct(it)),
            ],
          ]),
        ));
      }
      if (recent.isNotEmpty) {
        body.add(ZSection('Recently added',
            sub: 'Fresh from local shops',
            onAction: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => V2ProductList(title: 'Recently added', items: recent)))));
        body.add(_HScroll(items: recent.take(10).toList(), onOpen: _openProduct, newBadge: true));
      }
      if (items.isNotEmpty) {
        body.add(const ZSection('More to explore'));
        body.add(SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              for (final (i, t) in const ['All', 'Nearby', 'Deals', 'Top rated', 'New'].indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                ZChip(t, on: i == _more, onTap: () => setState(() => _more = i)),
              ],
            ],
          ),
        ));
        body.add(const SizedBox(height: 16));
        body.add(ProductGrid(items: moreList().take(20).toList(), onOpen: _openProduct));
      }
      if (stores.isEmpty) {
        body.add(const ZEmpty(
            icon: LucideIcons.store, title: 'No shops yet', body: 'Shops near you will show up here soon.'));
      }
    }

    return ZHeroScaffold(hero: hero, body: body, onRefresh: _refresh);
  }

  List<Widget> _loadingBody() => [
        const SizedBox(height: 12),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: ZSkeleton(height: 170, radius: 28)),
        const ZSection('Shop by category'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 12, runSpacing: 14, children: [
            for (var i = 0; i < 8; i++) const ZSkeleton(width: 72, height: 72, radius: 22),
          ]),
        ),
        const ZSection('Shops near you'),
        SizedBox(
          height: 200,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: const [
              ZSkeleton(width: 280, height: 200, radius: 28),
              SizedBox(width: 12),
              ZSkeleton(width: 280, height: 200, radius: 28),
            ],
          ),
        ),
      ];
}

/// Search words worth suggesting: the most common product words.
List<String> trendingSearches(List<ShopItem> items) {
  final top = [...items]..sort((a, b) => (b.product.rating ?? 0).compareTo(a.product.rating ?? 0));
  final seen = <String>{};
  final out = <String>[];
  for (final it in top) {
    final words = it.product.name.split(RegExp(r'[·,\-]')).first.trim();
    final short = words.split(' ').take(2).join(' ');
    if (short.length > 2 && seen.add(short.toLowerCase())) out.add(short);
    if (out.length >= 8) break;
  }
  return out;
}

class _SignInFirst extends StatelessWidget {
  const _SignInFirst();
  @override
  Widget build(BuildContext context) => ZPlainScaffold(
        child: ListView(children: const [
          ZTopBar(title: 'Notifications'),
          GuestPrompt(
              icon: LucideIcons.bell,
              title: 'Sign in for updates',
              body: 'Order updates and messages from shops show up here once you sign in.'),
        ]),
      );
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.text, required this.image});
  final String text, image;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(children: [
        Positioned.fill(child: ColoredBox(color: c.heroBg)),
        Positioned.fill(child: ZPhoto(image)),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                const Color(0xFF080519).withValues(alpha: 0.75),
                Colors.black.withValues(alpha: 0.05),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
              child: Text('LIMITED OFFER', style: ZT.overline.copyWith(color: Colors.white, fontSize: 10)),
            ),
            const Spacer(),
            SizedBox(
              width: 190,
              child: Text(text,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: ZT.titleL.copyWith(color: Colors.white)),
            ),
            const SizedBox(height: 10),
            ZButton('Shop now',
                kind: ZBtnKind.white,
                small: true,
                expand: false,
                icon: LucideIcons.arrowRight,
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const V2Results(query: '', deals: true)))),
          ]),
        ),
      ]),
    );
  }
}

class _AdCard extends StatelessWidget {
  const _AdCard({required this.ad});
  final Advertisement ad;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 150,
        color: c.heroBg,
        child: Stack(children: [
          const Positioned.fill(child: ZAurora(stars: false, strong: false)),
          Positioned(
            right: 14,
            top: 14,
            bottom: 14,
            width: 120,
            child: Transform.rotate(angle: 0.06, child: ZPhoto(ad.imageUrl, radius: 20)),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration:
                    BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
                child: Text('Ad', style: ZT.micro.copyWith(color: Colors.white)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 180,
                child: Text(ad.description,
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: ZT.titleS.copyWith(color: Colors.white)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.onTap});
  final ValueChanged<String> onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 3 * 12) / 4;
        return Wrap(spacing: 12, runSpacing: 14, children: [
          for (final (i, cat) in kCategories.indexed)
            ZTap(
              onTap: () => onTap(cat.$1),
              child: SizedBox(
                width: w,
                child: Column(children: [
                  Container(
                    width: w,
                    height: w * 0.92,
                    decoration: BoxDecoration(
                      color: i == 0 ? c.primarySoft : c.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: i == 0 ? Border.all(color: ZC.primary.withValues(alpha: 0.25)) : null,
                    ),
                    child: Icon(cat.$2, size: 26, color: i == 0 ? ZC.primary : c.textBrand),
                  ),
                  const SizedBox(height: 8),
                  Text(cat.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZT.caption.copyWith(color: i == 0 ? c.textBrand : c.text)),
                ]),
              ),
            ),
        ]);
      }),
    );
  }
}

class _HScroll extends StatelessWidget {
  const _HScroll({required this.items, required this.onOpen, this.newBadge = false});
  final List<ShopItem> items;
  final void Function(ShopItem) onOpen;
  final bool newBadge;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 316,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) =>
              ProductCard(item: items[i], badge: newBadge ? 'NEW' : null, onTap: () => onOpen(items[i])),
        ),
      );
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.rank, required this.item, required this.onTap});
  final int rank;
  final ShopItem item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final p = item.product;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 18, 10),
      radius: 24,
      onTap: onTap,
      child: Row(children: [
        ZPhoto(p.imageUrl, width: 64, height: 64, radius: 18),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.store.name, maxLines: 1, style: ZT.caption.copyWith(color: c.text3)),
            const SizedBox(height: 2),
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: c.text)),
            const SizedBox(height: 4),
            Row(children: [
              Text(rs(p.effectivePrice), style: ZT.priceS.copyWith(color: c.text, fontSize: 15)),
              if ((p.discount ?? 0) >= 20) ...[
                const SizedBox(width: 8),
                Container(
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(color: ZC.secondary, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(LucideIcons.flame, size: 10, color: Colors.white),
                    const SizedBox(width: 3),
                    Text('HOT', style: ZT.micro.copyWith(color: Colors.white)),
                  ]),
                ),
              ],
            ]),
          ]),
        ),
        Text(rank.toString().padLeft(2, '0'),
            style: ZT.displayL.copyWith(color: rank == 1 ? ZC.primary : c.surface3)),
      ]),
    );
  }
}

/// Full list of products for a "See all".
class V2ProductList extends StatelessWidget {
  const V2ProductList({super.key, required this.title, required this.items});
  final String title;
  final List<ShopItem> items;
  @override
  Widget build(BuildContext context) => ZPlainScaffold(
        child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          ZTopBar(title: title, sub: '${items.length} products'),
          const SizedBox(height: 8),
          ProductGrid(
              items: items,
              onOpen: (it) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Product(item: it)))),
        ]),
      );
}
