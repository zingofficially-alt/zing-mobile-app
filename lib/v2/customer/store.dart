// Customer v2 · Store details.
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import '../routes.dart';
import 'common.dart';
import 'inbox.dart';
import 'product.dart';

class V2Store extends StatefulWidget {
  const V2Store({super.key, required this.store});
  final Store store;
  @override
  State<V2Store> createState() => _V2StoreState();
}

class _V2StoreState extends State<V2Store> {
  late Store _s = widget.store;
  bool _hoursOpen = true;
  int _chip = 0;
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    Here.i.ensure();
    _reload();
  }

  Future<void> _reload() async {
    final fresh = await context.read<StoreProvider>().fetchStore(_s.id ?? '');
    if (fresh != null && mounted) setState(() => _s = fresh);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _call() {
    if (_s.phoneNumber.isEmpty) return zToast(context, 'This shop has not added a phone number', error: true);
    launchUrl(Uri.parse('tel:${_s.phoneNumber}'));
  }

  void _directions() {
    final l = _s.location;
    launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${l.latitude},${l.longitude}'),
        mode: LaunchMode.externalApplication);
  }

  void _share() => Share.share('${_s.name} on ZING${_s.description.isNotEmpty ? ' · ${_s.description}' : ''}');

  void _message() {
    final user = context.read<CustomUserProvider>().user;
    if (user == null) {
      Navigator.of(context).pushNamed(V2Routes.signIn);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => V2Chat(storeId: _s.id ?? '', title: _s.name, photo: _s.imageUrl, customerId: user.id)));
  }

  Future<void> _rate() async {
    final user = context.read<CustomUserProvider>().user;
    if (user == null) {
      Navigator.of(context).pushNamed(V2Routes.signIn);
      return;
    }
    double value = 5;
    final ok = await showZSheet<bool>(context, title: 'Rate ${_s.name}', builder: (ctx) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('How was your experience with this shop?', style: ZT.bodyM.copyWith(color: ZC.of(ctx).text2)),
        const SizedBox(height: 18),
        Center(
          child: RatingBar.builder(
            initialRating: 5,
            minRating: 1,
            itemSize: 40,
            itemPadding: const EdgeInsets.symmetric(horizontal: 4),
            itemBuilder: (_, __) => Icon(Icons.star_rounded, color: ZC.of(ctx).rating),
            onRatingUpdate: (v) => value = v,
          ),
        ),
        const SizedBox(height: 22),
        ZButton('Submit rating', onPressed: () => Navigator.pop(ctx, true)),
      ]);
    });
    if (ok == true) {
      await _s.submitRating(user.id, value);
      await _reload();
      if (mounted) zToast(context, 'Thanks for rating ${_s.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    context.watch<Here>();
    final fav = context.watch<CustomUserProvider>().isFavoriteStore(_s.id ?? '');
    final km = Here.i.km(_s);
    final status = _s.openStatus();
    final q = _q.text.trim().toLowerCase();
    var products = _s.products.where((p) => p.isAvailable).toList();
    if (q.isNotEmpty) products = products.where((p) => p.name.toLowerCase().contains(q)).toList();
    if (_chip == 1) products = products.where((p) => (p.discount ?? 0) > 0).toList();
    if (_chip == 2) products = products.where((p) => p.inStock).toList();
    if (_chip == 3) products.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    final delivery = (_s.deliveryOptions ?? []).any((o) => o.toLowerCase().contains('delivery')) ||
        (_s.deliveryOptions ?? []).isEmpty;
    final pickup = (_s.deliveryOptions ?? []).any((o) => o.toLowerCase().contains('pickup')) ||
        (_s.deliveryOptions ?? []).isEmpty;
    final ratingN = _s.ratingCount ?? _s.ratings.length;
    final hist = List<int>.filled(5, 0);
    for (final r in _s.ratings) {
      final i = r.score.round().clamp(1, 5) - 1;
      hist[i]++;
    }

    Widget action(IconData i, String l, VoidCallback onTap, {bool on = false}) => Expanded(
          child: ZTap(
            onTap: onTap,
            child: Container(
              height: 72,
              decoration: BoxDecoration(color: on ? ZC.primary : c.surface, borderRadius: BorderRadius.circular(20)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, size: 22, color: on ? Colors.white : c.textBrand),
                const SizedBox(height: 6),
                Text(l, style: ZT.caption.copyWith(color: on ? Colors.white : c.text)),
              ]),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: c.canvas,
      body: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Stack(clipBehavior: Clip.none, children: [
              SizedBox(height: 300, width: double.infinity, child: ZPhoto(_s.imageUrl, icon: LucideIcons.store)),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 120,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withValues(alpha: 0.35), Colors.transparent],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  child: Row(children: [
                    ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
                    const Spacer(),
                    ZCircle(LucideIcons.heart,
                        glass: true, color: fav ? ZC.secondary : null, onTap: () => toggleFavourite(context, _s)),
                    const SizedBox(width: 10),
                    ZCircle(LucideIcons.share2, glass: true, onTap: _share),
                  ]),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 268,
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                      color: c.canvas, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
                ),
              ),
              Positioned(
                left: 14,
                top: 222,
                child: Container(
                  width: 92,
                  height: 92,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: c.canvas, width: 4),
                    boxShadow: ZShadow.card(context),
                  ),
                  child: Text(initials(_s.name), style: ZT.titleL.copyWith(color: c.textBrand)),
                ),
              ),
            ]),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_s.name, style: ZT.displayL.copyWith(color: c.text, fontSize: 30)),
                const SizedBox(height: 6),
                Text([_s.category, if (_s.description.isNotEmpty) _s.description].join(' · '),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: ZT.bodyM.copyWith(color: c.text2)),
                const SizedBox(height: 10),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 6, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    ZRating(_s.ratingAvg),
                    if (ratingN > 0) Text(' (${compactCount(ratingN)} reviews)', style: ZT.bodyS.copyWith(color: c.text3)),
                  ]),
                  if (km != null)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(LucideIcons.mapPin, size: 14, color: c.text2),
                      const SizedBox(width: 4),
                      Text('${kmLabel(km)} away', style: ZT.bodyS.copyWith(color: c.text2)),
                    ]),
                  openPill(_s),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  action(LucideIcons.phone, 'Call', _call),
                  const SizedBox(width: 8),
                  action(LucideIcons.navigation, 'Directions', _directions),
                  const SizedBox(width: 8),
                  action(LucideIcons.messageCircle, 'Message', _message, on: true),
                  const SizedBox(width: 8),
                  action(LucideIcons.share2, 'Share', _share),
                ]),
                const SizedBox(height: 14),
                if (_s.openingHours != null)
                  ZCard(
                    radius: 24,
                    padding: const EdgeInsets.all(14),
                    onTap: () => setState(() => _hoursOpen = !_hoursOpen),
                    child: Column(children: [
                      Row(children: [
                        ZIconTile(LucideIcons.clock,
                            size: 36,
                            radius: 12,
                            bg: (status?.isOpen ?? true) ? c.successSoft : c.errorSoft,
                            fg: (status?.isOpen ?? true) ? c.success : c.error),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text((status?.isOpen ?? true) ? 'Open today' : 'Closed now',
                                style: ZT.labelL.copyWith(color: c.text)),
                            Text(status?.label ?? '', style: ZT.bodyS.copyWith(color: c.text2)),
                          ]),
                        ),
                        Icon(_hoursOpen ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18, color: c.text2),
                      ]),
                      if (_hoursOpen) ...[
                        const SizedBox(height: 10),
                        for (final (i, d) in _s.openingHours!.days.indexed)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(48, 4, 0, 4),
                            child: Row(children: [
                              Expanded(
                                  child: Text(OpeningHours.dayNames[i], style: ZT.bodyM.copyWith(color: c.text2))),
                              Text(
                                d.closed
                                    ? 'Closed'
                                    : d.isAllDay
                                        ? 'Open 24 hours'
                                        : '${DayHours.label(d.open)} – ${DayHours.label(d.close)}',
                                style: ZT.labelM.copyWith(color: d.closed ? c.error : c.text),
                              ),
                            ]),
                          ),
                      ],
                    ]),
                  ),
              ]),
            ),
          ),
          if ((_s.videos ?? []).isNotEmpty) ...[
            const SliverToBoxAdapter(child: ZSection('Photos & videos')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: _s.videos!.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    if (i == 0) return ZPhoto(_s.imageUrl, width: 120, height: 150, radius: 20);
                    final v = _s.videos![i - 1];
                    final id = RegExp(r'(?:v=|be/|shorts/)([\w-]{11})').firstMatch(v.url)?.group(1);
                    return ZTap(
                      onTap: () => launchUrl(Uri.parse(v.url), mode: LaunchMode.externalApplication),
                      child: Stack(alignment: Alignment.center, children: [
                        ZPhoto(id == null ? null : 'https://img.youtube.com/vi/$id/hqdefault.jpg',
                            width: 120, height: 150, radius: 20),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), shape: BoxShape.circle),
                          child: const Icon(LucideIcons.play, size: 20, color: ZC.primary),
                        ),
                      ]),
                    );
                  },
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: ZSection('Delivery options')),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                Expanded(
                  child: _OptionCard(
                    icon: LucideIcons.truck,
                    title: 'Home delivery',
                    sub: delivery ? 'Delivered by the store' : 'Not offered',
                    price: delivery ? rs(_s.deliveryCost ?? 0) : '—',
                    tone: ZTone.brand,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _OptionCard(
                    icon: LucideIcons.store,
                    title: 'Store pickup',
                    sub: pickup ? 'Collect from the shop' : 'Not offered',
                    price: pickup ? 'Free' : '—',
                    tone: ZTone.success,
                  ),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: ZSection('Location', action: 'Directions', onAction: _directions)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ZCard(
                padding: EdgeInsets.zero,
                radius: 24,
                onTap: _directions,
                child: Column(children: [
                  Container(
                    height: 120,
                    margin: const EdgeInsets.all(0),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: Stack(alignment: Alignment.center, children: [
                      Positioned.fill(child: CustomPaint(painter: _MapGrid(c.surface))),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(color: ZC.primary, shape: BoxShape.circle),
                        child: const Icon(LucideIcons.store, size: 20, color: Colors.white),
                      ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Icon(LucideIcons.mapPin, size: 16, color: c.textBrand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          km != null ? '${kmLabel(km)} from you · tap for directions' : 'Tap for directions',
                          style: ZT.bodyS.copyWith(color: c.text),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(child: ZSection('Products · ${_s.products.where((p) => p.isAvailable).length}')),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
                child: Row(children: [
                  Icon(LucideIcons.search, size: 18, color: c.text2),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _q,
                      onChanged: (_) => setState(() {}),
                      style: ZT.bodyM.copyWith(color: c.text),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search in ${_s.name}',
                        hintStyle: ZT.bodyM.copyWith(color: c.text3),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 62,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                itemCount: 4,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ZChip(const ['All', 'Deals', 'In stock', 'Top rated'][i],
                    on: _chip == i, onTap: () => setState(() => _chip = i)),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: products.isEmpty
                ? const ZEmpty(
                    icon: LucideIcons.packageOpen, title: 'No products', body: 'Nothing matches right now.', top: 8)
                : ProductGrid(
                    items: [for (final p in products) ShopItem(p, _s)],
                    onOpen: (it) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Product(item: it))),
                  ),
          ),
          SliverToBoxAdapter(child: ZSection('Ratings & reviews', action: 'Rate store', onAction: _rate)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
              child: ZCard(
                radius: 24,
                child: Row(children: [
                  Column(children: [
                    Text((_s.ratingAvg ?? 0).toStringAsFixed(1), style: ZT.displayXL.copyWith(color: c.text)),
                    RatingBarIndicator(
                      rating: _s.ratingAvg ?? 0,
                      itemSize: 14,
                      itemBuilder: (_, __) => Icon(Icons.star_rounded, color: c.rating),
                    ),
                    const SizedBox(height: 4),
                    Text('$ratingN rating${ratingN == 1 ? '' : 's'}', style: ZT.bodyS.copyWith(color: c.text2)),
                  ]),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(children: [
                      for (var s = 5; s >= 1; s--)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            SizedBox(width: 12, child: Text('$s', style: ZT.caption.copyWith(color: c.text2))),
                            const SizedBox(width: 6),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: _s.ratings.isEmpty ? 0 : hist[s - 1] / _s.ratings.length,
                                  minHeight: 6,
                                  backgroundColor: c.surface2,
                                  color: c.rating,
                                ),
                              ),
                            ),
                          ]),
                        ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.icon, required this.title, required this.sub, required this.price, required this.tone});
  final IconData icon;
  final String title, sub, price;
  final ZTone tone;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final (bg, fg) = ZPill.colors(context, tone);
    return ZCard(
      radius: 24,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ZIconTile(icon, size: 36, radius: 12, bg: bg, fg: fg),
        const SizedBox(height: 14),
        Text(title, style: ZT.labelL.copyWith(color: c.text)),
        const SizedBox(height: 4),
        Text(sub, style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12)),
        const SizedBox(height: 10),
        Text(price, style: ZT.priceS.copyWith(color: price == 'Free' ? c.success : c.text)),
      ]),
    );
  }
}

class _MapGrid extends CustomPainter {
  _MapGrid(this.line);
  final Color line;
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = line
      ..strokeWidth = 8;
    canvas.drawLine(Offset(0, s.height * 0.42), Offset(s.width, s.height * 0.42), p);
    canvas.drawLine(Offset(s.width * 0.25, 0), Offset(s.width * 0.25, s.height), p);
    canvas.drawLine(Offset(s.width * 0.68, 0), Offset(s.width * 0.68, s.height), p);
    canvas.drawLine(Offset(0, s.height * 0.85), Offset(s.width, s.height * 0.85), p..strokeWidth = 5);
  }

  @override
  bool shouldRepaint(_MapGrid o) => o.line != line;
}
