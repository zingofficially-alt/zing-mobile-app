// Customer v2 · Explore & Search: explore tab, search suggestions, results
// (products / shops), filters sheet, sort sheet and the no-results state.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/StoreProvider.dart';

import '../kit/kit.dart';
import 'common.dart';
import 'home.dart' show trendingSearches;
import 'product.dart';
import 'store.dart';

class RecentSearches {
  static const _k = 'v2_recent_searches';
  static Future<List<String>> load() async =>
      (await SharedPreferences.getInstance()).getStringList(_k) ?? [];
  static Future<void> add(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    final l = (p.getStringList(_k) ?? [])..removeWhere((e) => e.toLowerCase() == q.toLowerCase());
    l.insert(0, q);
    await p.setStringList(_k, l.take(8).toList());
  }

  static Future<void> remove(String q) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, (p.getStringList(_k) ?? [])..remove(q));
  }

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_k);
}

// ====================================================================== explore

class V2Explore extends StatefulWidget {
  const V2Explore({super.key});
  @override
  State<V2Explore> createState() => _V2ExploreState();
}

class _V2ExploreState extends State<V2Explore> {
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await RecentSearches.load();
    if (mounted) setState(() => _recent = r);
  }

  void _search([String? q]) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Search(initial: q)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final stores = context.watch<StoreProvider>().activeStores;
    final items = allItems(context);
    final popular = trendingSearches(items);
    final counts = <String, int>{};
    for (final s in stores) {
      counts[s.category.toLowerCase()] = (counts[s.category.toLowerCase()] ?? 0) + 1;
    }
    final canPop = Navigator.of(context).canPop();
    return ZHeroScaffold(
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (canPop) ...[
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
            const SizedBox(height: 14),
          ],
          Text('DISCOVER', style: ZT.overline.copyWith(color: c.heroTextMuted)),
          const SizedBox(height: 6),
          Text('Explore', style: ZT.displayXL.copyWith(color: Colors.white)),
          const SizedBox(height: 18),
          ZSearchBar(onTap: _search),
        ]),
      ),
      body: [
        if (_recent.isNotEmpty) ...[
          ZSection('Recent searches', top: 22, action: 'Clear', onAction: () async {
            await RecentSearches.clear();
            _load();
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in _recent)
                ZChip(r, icon: LucideIcons.clock, trailing: LucideIcons.x, onTap: () => _search(r)),
            ]),
          ),
        ],
        if (popular.isNotEmpty) ...[
          ZSection('Popular right now', top: _recent.isEmpty ? 22 : 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (i, p) in popular.indexed)
                _PopChip(p, hot: i < 3, onTap: () => _search(p)),
            ]),
          ),
        ],
        const ZSection('Browse categories'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LayoutBuilder(builder: (context, box) {
            final w = (box.maxWidth - 12) / 2;
            return Wrap(spacing: 12, runSpacing: 12, children: [
              for (final (i, cat) in kCategories.indexed)
                _CategoryTile(
                  w: w,
                  name: cat.$1,
                  icon: cat.$2,
                  count: counts[cat.$1.toLowerCase()] ?? 0,
                  featured: i == 0,
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => V2Results(query: '', category: cat.$1, shops: true))),
                ),
            ]);
          }),
        ),
      ],
    );
  }
}

class _PopChip extends StatelessWidget {
  const _PopChip(this.label, {required this.hot, required this.onTap});
  final String label;
  final bool hot;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ZTap(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: c.borderSubtle),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(hot ? LucideIcons.flame : LucideIcons.trendingUp, size: 16, color: hot ? ZC.secondary : c.textBrand),
          const SizedBox(width: 6),
          Text(label, style: ZT.labelM.copyWith(color: c.text)),
        ]),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(
      {required this.w, required this.name, required this.icon, required this.count, required this.featured, required this.onTap});
  final double w;
  final String name;
  final IconData icon;
  final int count;
  final bool featured;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fg = featured ? Colors.white : c.text;
    return ZTap(
      onTap: onTap,
      child: Container(
        width: w,
        height: 98,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
        child: Stack(children: [
          if (featured) const Positioned.fill(child: ZAurora(stars: false)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: featured ? Colors.white.withValues(alpha: 0.18) : c.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 18, color: featured ? Colors.white : c.textBrand),
                ),
                const Spacer(),
                Icon(LucideIcons.arrowRight, size: 16, color: featured ? Colors.white : c.text3),
              ]),
              const Spacer(),
              Text(name, style: ZT.labelL.copyWith(color: fg)),
              Text('$count shop${count == 1 ? '' : 's'}',
                  style: ZT.bodyS.copyWith(color: featured ? c.heroTextMuted : c.text2, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ======================================================================= search

class V2Search extends StatefulWidget {
  const V2Search({super.key, this.initial});
  final String? initial;
  @override
  State<V2Search> createState() => _V2SearchState();
}

class _V2SearchState extends State<V2Search> {
  late final _q = TextEditingController(text: widget.initial ?? '');
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    RecentSearches.load().then((r) => mounted ? setState(() => _recent = r) : null);
    if ((widget.initial ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _go(widget.initial!, replace: true));
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _go(String q, {bool replace = false, Store? store}) {
    RecentSearches.add(q);
    final route = MaterialPageRoute(
        builder: (_) => store != null ? V2Store(store: store) : V2Results(query: q));
    replace ? Navigator.of(context).pushReplacement(route) : Navigator.of(context).push(route);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final q = _q.text.trim().toLowerCase();
    final items = allItems(context);
    final stores = context.watch<StoreProvider>().activeStores;
    final words = <String>{};
    final prodHits = <ShopItem>[];
    for (final it in items) {
      final n = it.product.name.toLowerCase();
      if (q.isNotEmpty && n.contains(q)) {
        if (prodHits.length < 2) prodHits.add(it);
        final m = RegExp('\\b(${RegExp.escape(q)}\\w*)(\\s\\w+)?').firstMatch(n);
        if (m != null) words.add(m.group(0)!);
      }
    }
    final storeHits = q.isEmpty ? <Store>[] : stores.where((s) => s.name.toLowerCase().contains(q)).take(2).toList();
    final catHits = q.isEmpty ? [] : kCategories.where((k) => k.$1.toLowerCase().contains(q)).toList();

    Widget hl(String text) {
      final i = text.toLowerCase().indexOf(q);
      if (q.isEmpty || i < 0) return Text(text, style: ZT.bodyL.copyWith(color: c.text));
      return Text.rich(TextSpan(style: ZT.bodyL.copyWith(color: c.text), children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(text: text.substring(i, i + q.length), style: const TextStyle(fontWeight: FontWeight.w800)),
        TextSpan(text: text.substring(i + q.length)),
      ]));
    }

    Widget row(Widget lead, Widget title, String? sub, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(children: [
              lead,
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  title,
                  if (sub != null) Text(sub, style: ZT.bodyS.copyWith(color: c.text2, fontSize: 12)),
                ]),
              ),
              Transform.rotate(angle: -0.785, child: Icon(LucideIcons.arrowDown, size: 16, color: c.text3)),
            ]),
          ),
        );
    Widget tile(IconData i) => ZIconTile(i, size: 36, radius: 12, bg: c.surface, fg: c.text2);

    return ZPlainScaffold(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, onTap: () => Navigator.pop(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.only(left: 14, right: 6),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: ZC.primary, width: 1.5),
                ),
                child: Row(children: [
                  Icon(LucideIcons.search, size: 18, color: c.textBrand),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _q,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (v) => v.trim().isEmpty ? null : _go(v.trim()),
                      style: ZT.bodyL.copyWith(color: c.text),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search products, shops, categories',
                        hintStyle: ZT.bodyM.copyWith(color: c.text3),
                      ),
                    ),
                  ),
                  if (_q.text.isNotEmpty)
                    ZCircle(LucideIcons.x,
                        size: 28, iconSize: 14, bg: c.surface2, shadow: false, onTap: () => setState(_q.clear)),
                ]),
              ),
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            for (final w in words.take(3)) row(tile(LucideIcons.search), hl(w), null, () => _go(w)),
            for (final k in catHits)
              row(tile(k.$2), hl(k.$1), 'Category',
                  () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => V2Results(query: '', category: k.$1, shops: true)))),
            for (final it in prodHits)
              row(
                tile(categoryIcon(it.store.category)),
                hl(it.product.name),
                'in ${it.store.category.isEmpty ? it.store.name : it.store.category}',
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Product(item: it))),
              ),
            for (final s in storeHits)
              row(tile(LucideIcons.store), hl(s.name),
                  ['Shop', if (Here.i.km(s) != null) kmLabel(Here.i.km(s))].join(' · '), () => _go(q, store: s)),
            if (_recent.isNotEmpty) ...[
              const ZOverline('Recent', padding: EdgeInsets.fromLTRB(20, 20, 20, 10)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in _recent)
                    ZChip(r, icon: LucideIcons.clock, onTap: () {
                      _q.text = r;
                      _go(r);
                    }),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

// ====================================================================== results

enum ZSort { recommended, nearest, topRated, priceLow, priceHigh, newest }

const _sortLabels = {
  ZSort.recommended: 'Recommended',
  ZSort.nearest: 'Nearest first',
  ZSort.topRated: 'Top rated',
  ZSort.priceLow: 'Price: low to high',
  ZSort.priceHigh: 'Price: high to low',
  ZSort.newest: 'Newest',
};

class Filters {
  double? maxKm = 5;
  String? category;
  double? minPrice, maxPrice;
  double minRating = 0;
  bool openNow = false, delivery = false, deals = false;
  int get count =>
      [maxKm != null, category != null, minPrice != null || maxPrice != null, minRating > 0, openNow, delivery, deals]
          .where((e) => e)
          .length;
}

class V2Results extends StatefulWidget {
  const V2Results({super.key, required this.query, this.category, this.shops = false, this.deals = false});
  final String query;
  final String? category;
  final bool shops, deals;
  @override
  State<V2Results> createState() => _V2ResultsState();
}

class _V2ResultsState extends State<V2Results> {
  late final _q = TextEditingController(text: widget.query);
  late int _tab = widget.shops ? 1 : 0;
  ZSort _sort = ZSort.recommended;
  final _f = Filters();

  @override
  void initState() {
    super.initState();
    _f.category = widget.category;
    _f.deals = widget.deals;
    if (widget.category != null || widget.deals || widget.query.isEmpty) _f.maxKm = null;
    Here.i.ensure();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool _storeOk(Store s) {
    final k = Here.i.km(s);
    if (_f.maxKm != null && k != null && k > _f.maxKm!) return false;
    if (_f.category != null && s.category.toLowerCase() != _f.category!.toLowerCase()) return false;
    if (_f.openNow && !(s.openStatus()?.isOpen ?? true)) return false;
    if (_f.delivery && !(s.deliveryOptions ?? []).any((o) => o.toLowerCase().contains('delivery'))) return false;
    if (_f.minRating > 0 && (s.ratingAvg ?? 0) < _f.minRating) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    context.watch<Here>();
    final q = _q.text.trim().toLowerCase();
    final stores = context.watch<StoreProvider>().activeStores.where(_storeOk).toList();
    final items = allItems(context).where((it) {
      if (!_storeOk(it.store)) return false;
      final p = it.product;
      if (q.isNotEmpty &&
          !p.name.toLowerCase().contains(q) &&
          !(p.description ?? '').toLowerCase().contains(q) &&
          !it.store.category.toLowerCase().contains(q)) {
        return false;
      }
      if (_f.minPrice != null && p.effectivePrice < _f.minPrice!) return false;
      if (_f.maxPrice != null && p.effectivePrice > _f.maxPrice!) return false;
      if (_f.deals && (p.discount ?? 0) <= 0) return false;
      return true;
    }).toList();
    final shopHits = stores.where((s) {
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q) ||
          s.products.any((p) => p.name.toLowerCase().contains(q));
    }).toList();

    double km(Store s) => Here.i.km(s) ?? 1e9;
    switch (_sort) {
      case ZSort.nearest:
        items.sort((a, b) => km(a.store).compareTo(km(b.store)));
        shopHits.sort((a, b) => km(a).compareTo(km(b)));
      case ZSort.topRated:
        items.sort((a, b) => (b.product.rating ?? 0).compareTo(a.product.rating ?? 0));
        shopHits.sort((a, b) => (b.ratingAvg ?? 0).compareTo(a.ratingAvg ?? 0));
      case ZSort.priceLow:
        items.sort((a, b) => a.product.effectivePrice.compareTo(b.product.effectivePrice));
      case ZSort.priceHigh:
        items.sort((a, b) => b.product.effectivePrice.compareTo(a.product.effectivePrice));
      case ZSort.newest:
        items.sort((a, b) =>
            (b.product.createdAt ?? DateTime(2000)).compareTo(a.product.createdAt ?? DateTime(2000)));
      case ZSort.recommended:
        break;
    }

    final empty = _tab == 0 ? items.isEmpty : shopHits.isEmpty;
    final chips = <Widget>[
      if (_f.maxKm != null) _fchip('Within ${_f.maxKm!.round()} km', () => setState(() => _f.maxKm = null)),
      if (_f.category != null) _fchip(_f.category!, () => setState(() => _f.category = null)),
      if (_f.openNow) _fchip('Open now', () => setState(() => _f.openNow = false)),
      if (_f.delivery) _fchip('Delivery', () => setState(() => _f.delivery = false)),
      if (_f.deals) _fchip('Deals', () => setState(() => _f.deals = false)),
      if (_f.minRating > 0) _fchip('${_f.minRating}★ & up', () => setState(() => _f.minRating = 0)),
      if (_f.minPrice != null || _f.maxPrice != null)
        _fchip('Price', () => setState(() => _f.minPrice = _f.maxPrice = null)),
    ];
    final title = q.isNotEmpty ? _q.text.trim() : (_f.category ?? (_f.deals ? 'Deals' : 'All'));

    return ZPlainScaffold(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, onTap: () => Navigator.pop(context)),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute(builder: (_) => V2Search(initial: null))),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24)),
                  child: Row(children: [
                    Icon(LucideIcons.search, size: 18, color: c.text2),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(title,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyL.copyWith(color: c.text))),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ZCircle(LucideIcons.slidersHorizontal,
                bg: c.inverse,
                color: c.textInverse,
                shadow: false,
                badge: _f.count > 0 ? '${_f.count}' : null,
                tooltip: 'Filters',
                onTap: _openFilters),
          ]),
        ),
        if (!empty || _tab == 1 || items.isNotEmpty || shopHits.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZSegmented(
              items: ['Products · ${items.length}', 'Shops · ${shopHits.length}'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          if (chips.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                itemCount: chips.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => chips[i],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Row(children: [
              Expanded(
                child: Text(
                  _tab == 0
                      ? '${items.length} result${items.length == 1 ? '' : 's'}${Here.i.pos != null ? ' near you' : ''}'
                      : '${shopHits.length} shop${shopHits.length == 1 ? '' : 's'}${q.isEmpty ? '' : ' sell ${_q.text.trim()}'}',
                  style: ZT.bodyS.copyWith(color: c.text2),
                ),
              ),
              ZTap(
                onTap: _openSort,
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    Icon(LucideIcons.arrowUp, size: 14, color: c.text),
                    const SizedBox(width: 4),
                    Text(_sortLabels[_sort]!, style: ZT.labelS.copyWith(color: c.text)),
                    const SizedBox(width: 4),
                    Icon(LucideIcons.chevronDown, size: 14, color: c.text),
                  ]),
                ),
              ),
            ]),
          ),
        ],
        Expanded(
          child: empty
              ? ListView(children: [
                  ZEmpty(
                    icon: LucideIcons.packageSearch,
                    title: q.isEmpty ? 'Nothing here yet' : 'No results for \u201c${_q.text.trim()}\u201d',
                    body: 'Check the spelling, try a broader word, or widen the distance filter.',
                    button: 'Show all categories',
                    onButton: () => Navigator.of(context)
                        .pushReplacement(MaterialPageRoute(builder: (_) => const V2Explore())),
                  ),
                  if (q.isNotEmpty) ...[
                    const ZOverline('Try searching for'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in trendingSearches(allItems(context, listen: false)).take(6))
                          ZChip(t,
                              onTap: () => Navigator.of(context)
                                  .pushReplacement(MaterialPageRoute(builder: (_) => V2Results(query: t)))),
                      ]),
                    ),
                  ],
                ])
              : _tab == 0
                  ? ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                      ProductGrid(
                          items: items,
                          onOpen: (it) =>
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Product(item: it)))),
                    ])
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                      itemCount: shopHits.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => StoreRow(
                        store: shopHits[i],
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => V2Store(store: shopHits[i]))),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _fchip(String label, VoidCallback onX) {
    final c = ZC.of(context);
    return ZTap(
      onTap: onX,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          Text(label, style: ZT.labelM.copyWith(color: c.textBrand)),
          const SizedBox(width: 6),
          Icon(LucideIcons.x, size: 14, color: c.textBrand),
        ]),
      ),
    );
  }

  void _openSort() {
    showZSheet(context, title: 'Sort by', builder: (ctx) {
      final c = ZC.of(ctx);
      var sel = _sort;
      return StatefulBuilder(
        builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final s in ZSort.values)
            GestureDetector(
              onTap: () => set(() => sel = s),
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: sel == s ? c.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(children: [
                  Expanded(
                      child: Text(_sortLabels[s]!,
                          style: ZT.labelL.copyWith(color: sel == s ? c.textBrand : c.text))),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sel == s ? ZC.primary : null,
                      border: sel == s ? null : Border.all(color: c.borderStrong, width: 1.5),
                    ),
                    child: sel == s ? const Icon(LucideIcons.check, size: 13, color: Colors.white) : null,
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 14),
          ZButton('Apply', onPressed: () {
            setState(() => _sort = sel);
            Navigator.pop(ctx);
          }),
        ]),
      );
    });
  }

  void _openFilters() {
    final minC = TextEditingController(text: _f.minPrice?.round().toString() ?? '');
    final maxC = TextEditingController(text: _f.maxPrice?.round().toString() ?? '');
    const stops = [1.0, 5.0, 10.0, 25.0, -1.0];
    showZSheet(context,
        title: 'Filters',
        scroll: true,
        right: ZButton('Reset', kind: ZBtnKind.muted, small: true, expand: false, onPressed: () {
          setState(() {
            _f
              ..maxKm = null
              ..category = null
              ..minPrice = null
              ..maxPrice = null
              ..minRating = 0
              ..openNow = false
              ..delivery = false
              ..deals = false;
          });
          Navigator.pop(context);
        }), builder: (ctx) {
      final c = ZC.of(ctx);
      return StatefulBuilder(builder: (ctx, set) {
        final si = _f.maxKm == null ? 4 : stops.indexOf(_f.maxKm!).clamp(0, 3);
        Widget label(String t, [String? r]) => Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10),
              child: Row(children: [
                Expanded(child: Text(t, style: ZT.titleS.copyWith(color: c.text))),
                if (r != null) Text(r, style: ZT.labelM.copyWith(color: c.textBrand)),
              ]),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          label('Distance', _f.maxKm == null ? 'Any distance' : 'Within ${_f.maxKm!.round()} km'),
          SliderTheme(
            data: SliderTheme.of(ctx).copyWith(
              activeTrackColor: ZC.primary,
              inactiveTrackColor: c.surface2,
              thumbColor: Colors.white,
              overlayShape: SliderComponentShape.noOverlay,
              trackHeight: 6,
            ),
            child: Slider(
              value: si.toDouble(),
              min: 0,
              max: 4,
              divisions: 4,
              onChanged: (v) => set(() => _f.maxKm = stops[v.round()] < 0 ? null : stops[v.round()]),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final t in ['1 km', '5', '10', '25', 'Any']) Text(t, style: ZT.bodyS.copyWith(color: c.text3, fontSize: 11)),
          ]),
          label('Category'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in kCategories)
              ZChip(k.$1, on: _f.category == k.$1, onTap: () => set(() => _f.category = _f.category == k.$1 ? null : k.$1)),
          ]),
          label('Price (Rs)'),
          Row(children: [
            Expanded(child: ZField(label: 'Min', controller: minC, keyboard: TextInputType.number)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('–', style: ZT.titleM.copyWith(color: c.text3))),
            Expanded(child: ZField(label: 'Max', controller: maxC, keyboard: TextInputType.number)),
          ]),
          label('Rating'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in [0.0, 3.0, 4.0, 4.5])
              ZChip(r == 0 ? 'Any' : '${r == r.roundToDouble() ? r.round() : r}★ & up',
                  on: _f.minRating == r, onTap: () => set(() => _f.minRating = r)),
          ]),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(20)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(children: [
              Row(children: [
                Expanded(child: Text('Open now', style: ZT.labelL.copyWith(color: c.text))),
                ZToggle(_f.openNow, onChanged: (v) => set(() => _f.openNow = v)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text('Offers delivery', style: ZT.labelL.copyWith(color: c.text))),
                ZToggle(_f.delivery, onChanged: (v) => set(() => _f.delivery = v)),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
                flex: 2,
                child: ZButton('Reset', kind: ZBtnKind.muted, onPressed: () {
                  set(() {
                    _f
                      ..maxKm = null
                      ..category = null
                      ..minRating = 0
                      ..openNow = false
                      ..delivery = false;
                    minC.clear();
                    maxC.clear();
                  });
                })),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: ZButton('Show results', onPressed: () {
                setState(() {
                  _f.minPrice = double.tryParse(minC.text);
                  _f.maxPrice = double.tryParse(maxC.text);
                });
                Navigator.pop(ctx);
              }),
            ),
          ]),
        ]);
      });
    });
  }
}
