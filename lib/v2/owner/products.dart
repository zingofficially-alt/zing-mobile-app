// Store owner v2 · Products: product list with filters, product menu, update
// stock, delete confirm, empty state, add / edit product with photo upload.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';

import '../customer/product.dart' show QtyStepper;
import '../kit/kit.dart';
import 'owner_data.dart';
import 'shell.dart';
import 'store_form.dart';

class V2OwnerProducts extends StatefulWidget {
  const V2OwnerProducts({super.key});
  @override
  State<V2OwnerProducts> createState() => _V2OwnerProductsState();
}

class _V2OwnerProductsState extends State<V2OwnerProducts> {
  int _filter = 0;
  String _q = '';

  void _add() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2ProductForm()));

  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final c = ZC.of(context);
    final all = d.products;
    final low = all.where((p) => p.lowStock).length;
    final out = all.where((p) => !p.inStock).length;
    var list = all.where((p) => _q.isEmpty || p.name.toLowerCase().contains(_q.toLowerCase())).toList();
    if (_filter == 1) list = list.where((p) => p.lowStock).toList();
    if (_filter == 2) list = list.where((p) => !p.inStock).toList();
    return ZHeroScaffold(
      onRefresh: () => d.loadProducts(),
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => OwnerTab.i.go(0)),
            const Spacer(),
            ZButton('Add product', small: true, expand: false, kind: ZBtnKind.white, icon: LucideIcons.plus, onPressed: _add),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('STORE MANAGEMENT', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Text('Your products', style: ZT.displayL.copyWith(color: ZC.heroText)),
            const SizedBox(height: 4),
            Text(all.isEmpty ? 'No products yet' : '${all.length} products in your store',
                style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
          ]),
        ),
        if (all.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: _GlassSearch(hint: 'Search your products', onChanged: (v) => setState(() => _q = v)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Row(children: [
              ZChip('All · ${all.length}', on: _filter == 0, glass: _filter != 0, onTap: () => setState(() => _filter = 0)),
              const SizedBox(width: 8),
              ZChip('Low stock · $low', on: _filter == 1, glass: _filter != 1, onTap: () => setState(() => _filter = 1)),
              const SizedBox(width: 8),
              ZChip('Out of stock · $out', on: _filter == 2, glass: _filter != 2, onTap: () => setState(() => _filter = 2)),
            ]),
          ),
        ] else
          const SizedBox(height: 28),
      ]),
      body: [
        if (all.isEmpty)
          ZEmpty(
            icon: LucideIcons.packagePlus,
            title: 'No products yet',
            body: 'Add your first product so customers can find it in your store.',
            button: 'Add your first product',
            buttonIcon: LucideIcons.plus,
            onButton: _add,
          )
        else ...[
          Container(
            margin: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Icon(LucideIcons.info, size: 16, color: c.textBrand),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Tap a product to update its stock. Press and hold for more options.',
                    style: ZT.bodyS.copyWith(color: c.textBrand)),
              ),
            ]),
          ),
          if (list.isEmpty)
            const ZEmpty(icon: LucideIcons.searchX, title: 'Nothing here', body: 'No products match this filter.', top: 10)
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: list.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, mainAxisSpacing: 14, crossAxisSpacing: 12, childAspectRatio: 0.62),
                itemBuilder: (_, i) => _OwnerProductCard(list[i]),
              ),
            ),
        ],
      ],
    );
  }
}

class _GlassSearch extends StatelessWidget {
  const _GlassSearch({required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Row(children: [
          const Icon(LucideIcons.search, size: 18, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: ZT.bodyM.copyWith(color: Colors.white),
              cursorColor: Colors.white,
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: hint,
                hintStyle: ZT.bodyM.copyWith(color: Colors.white70),
              ),
            ),
          ),
        ]),
      );
}

class _OwnerProductCard extends StatelessWidget {
  const _OwnerProductCard(this.p);
  final Product p;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final out = !p.inStock;
    return GestureDetector(
      onTap: () => updateStock(context, p),
      onLongPress: () => productMenu(context, p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Opacity(opacity: out ? 0.5 : 1, child: ZPhoto(p.imageUrl ?? '', icon: LucideIcons.package)),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: ZCircle(LucideIcons.ellipsisVertical,
                  size: 30, iconSize: 16, bg: Colors.white, color: const Color(0xFF0D0D15),
                  onTap: () => productMenu(context, p)),
            ),
            if (p.lowStock || out)
              Positioned(
                top: 10,
                left: 10,
                child: ZPill(out ? (p.isAvailable ? 'Out of stock' : 'Unavailable') : 'Low stock',
                    tone: out ? ZTone.error : ZTone.warning, solidBg: true),
              ),
            Positioned(
              bottom: 8,
              right: 8,
              child: ZCircle(LucideIcons.pencil,
                  size: 32, iconSize: 15, bg: c.inverse, color: c.textInverse,
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => V2ProductForm(product: p)))),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZT.labelL.copyWith(color: c.text)),
        const SizedBox(height: 2),
        Row(children: [
          Text(rs(p.effectivePrice), style: ZT.priceS.copyWith(color: c.text)),
          if ((p.discount ?? 0) > 0) ...[
            const SizedBox(width: 6),
            Text('-${p.discount!.round()}%', style: ZT.labelS.copyWith(color: ZC.secondary)),
          ],
        ]),
        const SizedBox(height: 2),
        Row(children: [
          Icon(LucideIcons.box, size: 12, color: out ? c.error : (p.lowStock ? c.warning : c.text3)),
          const SizedBox(width: 4),
          Text(p.isAvailable ? '${p.quantity} in stock' : 'Hidden from customers',
              style: ZT.caption.copyWith(color: out ? c.error : (p.lowStock ? c.warning : c.text3))),
        ]),
      ]),
    );
  }
}

/// Product options sheet from the design.
Future<void> productMenu(BuildContext context, Product p) => showZSheet(context, builder: (ctx) {
      final c = ZC.of(ctx);
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(width: 52, height: 52, child: ZPhoto(p.imageUrl ?? '', icon: LucideIcons.package))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: ZT.labelL.copyWith(color: c.text)),
              Text(rs(p.effectivePrice), style: ZT.priceS.copyWith(color: c.textBrand)),
              if (p.lowStock) Text('\u2022 Low stock \u00b7 ${p.quantity} left', style: ZT.caption.copyWith(color: c.warning)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        ZRow(LucideIcons.pencil, 'Edit product', sub: 'Photo, name, price and description', onTap: () {
          Navigator.pop(ctx);
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2ProductForm(product: p)));
        }),
        ZRow(LucideIcons.box, 'Update stock', sub: '${p.quantity} in stock', onTap: () {
          Navigator.pop(ctx);
          updateStock(context, p);
        }),
        ZRow(p.isAvailable ? LucideIcons.eyeOff : LucideIcons.eye,
            p.isAvailable ? 'Mark as unavailable' : 'Mark as available',
            sub: p.isAvailable ? 'Hide it from customers without deleting' : 'Show it to customers again',
            onTap: () async {
          Navigator.pop(ctx);
          try {
            await OwnerData.i.setAvailable(p, !p.isAvailable);
            if (context.mounted) zToast(context, p.isAvailable ? 'Product hidden' : 'Product visible again');
          } catch (e) {
            if (context.mounted) zToast(context, friendlyError(e), error: true);
          }
        }),
        ZRow(LucideIcons.trash2, 'Delete product', danger: true, chevron: false, onTap: () async {
          Navigator.pop(ctx);
          final ok = await zConfirm(context,
              title: 'Delete this product?',
              body: '${p.name} will be removed from your store. This cannot be undone.',
              confirm: 'Delete product');
          if (!ok) return;
          try {
            await OwnerData.i.deleteProduct(p);
            if (context.mounted) zToast(context, 'Product deleted');
          } catch (e) {
            if (context.mounted) zToast(context, friendlyError(e), error: true);
          }
        }),
      ]);
    });

Future<void> updateStock(BuildContext context, Product p) async {
  var qty = p.quantity;
  final v = await showZSheet<int>(context,
      title: 'Update stock',
      builder: (ctx) => StatefulBuilder(
            builder: (ctx, set) => Column(mainAxisSize: MainAxisSize.min, children: [
              Text(p.name, style: ZT.bodyM.copyWith(color: ZC.of(ctx).text2)),
              const SizedBox(height: 18),
              QtyStepper(value: qty, onMinus: qty > 0 ? () => set(() => qty--) : null, onPlus: () => set(() => qty++)),
              const SizedBox(height: 22),
              ZButton('Save stock', icon: LucideIcons.check, onPressed: () => Navigator.pop(ctx, qty)),
            ]),
          ));
  if (v == null || v == p.quantity) return;
  try {
    await OwnerData.i.setStock(p, v);
    if (context.mounted) zToast(context, 'Stock updated');
  } catch (e) {
    if (context.mounted) zToast(context, friendlyError(e), error: true);
  }
}

// ------------------------------------------------------------ product form

class V2ProductForm extends StatefulWidget {
  const V2ProductForm({super.key, this.product});
  final Product? product;
  @override
  State<V2ProductForm> createState() => _V2ProductFormState();
}

class _V2ProductFormState extends State<V2ProductForm> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _desc = TextEditingController(text: widget.product?.description);
  late final _price = TextEditingController(text: widget.product == null ? '' : widget.product!.price.toStringAsFixed(0));
  late final _discount = TextEditingController(
      text: (widget.product?.discount ?? 0) > 0 ? widget.product!.discount!.toStringAsFixed(0) : '');
  late final _qty = TextEditingController(text: widget.product == null ? '' : '${widget.product!.quantity}');
  late bool _available = widget.product?.isAvailable ?? true;
  File? _photo;
  String? _uploadError;
  bool _tried = false;

  bool get _edit => widget.product != null;
  String? get _nameErr => _tried && _name.text.trim().isEmpty ? 'Please enter a product name' : null;
  String? get _priceErr => _tried && (double.tryParse(_price.text.trim()) ?? 0) <= 0 ? 'Enter a price' : null;
  String? get _qtyErr => _tried && int.tryParse(_qty.text.trim()) == null ? 'Enter a quantity' : null;
  String? get _discErr {
    final t = _discount.text.trim();
    if (!_tried || t.isEmpty) return null;
    final v = double.tryParse(t);
    return v == null || v < 0 || v >= 100 ? '0 to 99' : null;
  }

  Future<void> _save() async {
    setState(() {
      _tried = true;
      _uploadError = null;
    });
    if ([_nameErr, _priceErr, _qtyErr, _discErr].any((e) => e != null)) return;
    final d = OwnerData.i;
    var url = widget.product?.imageUrl;
    if (_photo != null) {
      showBusy(context, 'Uploading image\u2026', 'Then we ${_edit ? 'update' : 'create'} your product. Please keep the app open.');
      try {
        url = await d.uploadProductPhoto(_photo!);
      } catch (_) {
        if (!mounted) return;
        Navigator.of(context).pop();
        setState(() => _uploadError = 'Image upload failed');
        return;
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    }
    if (!mounted) return;
    showBusy(context, _edit ? 'Updating product\u2026' : 'Creating product\u2026', 'Saving your product details.');
    try {
      final p = Product(
        id: widget.product?.id ?? '',
        name: _name.text.trim(),
        description: _desc.text.trim(),
        price: double.parse(_price.text.trim()),
        discount: double.tryParse(_discount.text.trim()),
        quantity: int.parse(_qty.text.trim()),
        isAvailable: _available,
        imageUrl: url,
        rating: widget.product?.rating,
      );
      await d.saveProduct(p);
      if (!mounted) return;
      Navigator.of(context).pop();
      Navigator.of(context).pop();
      zToast(context, _edit ? 'Product updated' : 'Product created');
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      zToast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    return ZHeroScaffold(
      hero: ZTopBar(
        glass: true,
        close: true,
        over: _edit ? widget.product!.name : 'New product',
        title: _edit ? 'Edit product' : 'Add product',
        sub: _edit ? 'Update stock, price or details.' : 'Fill in what customers will see.',
        bottomPad: 28,
      ),
      body: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PhotoBox(
              file: _photo,
              url: widget.product?.imageUrl,
              title: 'Tap to add a product photo',
              sub: _uploadError != null
                  ? 'Check your connection and tap to try again'
                  : 'Take a photo or choose from your gallery',
              error: _uploadError,
              height: 220,
              onTap: () async {
                final f = await pickPhoto(context, title: 'Add product photo');
                if (f != null) {
                  setState(() {
                    _photo = f;
                    _uploadError = null;
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            ZField(
                label: 'Product name',
                hint: 'e.g. Studio Max Wireless Headphones',
                controller: _name,
                error: _nameErr,
                onChanged: (_) => _tried ? setState(() {}) : null),
            const SizedBox(height: 12),
            ZField(
                label: 'Product description',
                hint: 'Tell customers what makes it special',
                controller: _desc,
                maxLines: 4),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: ZField(
                    label: 'Price',
                    hint: '0',
                    prefixText: 'Rs ',
                    icon: LucideIcons.tag,
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    controller: _price,
                    error: _priceErr),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ZField(
                    label: 'Quantity',
                    hint: '0',
                    icon: LucideIcons.box,
                    keyboard: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    controller: _qty,
                    error: _qtyErr),
              ),
            ]),
            const SizedBox(height: 12),
            ZField(
                label: 'Discount % (optional)',
                hint: '0',
                icon: LucideIcons.percent,
                keyboard: TextInputType.number,
                inputFormatters: digits,
                controller: _discount,
                error: _discErr),
            const SizedBox(height: 12),
          ]),
        ),
        ZGroup([
          ZRow(LucideIcons.eye, 'Show to customers',
              sub: _available ? 'Customers can see and buy it' : 'Hidden from your store page',
              toggle: _available,
              onToggle: (v) => setState(() => _available = v)),
        ]),
        if (_edit) ...[
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZButton('Delete product', kind: ZBtnKind.dangerSoft, icon: LucideIcons.trash2, onPressed: () async {
              final ok = await zConfirm(context,
                  title: 'Delete this product?',
                  body: '${widget.product!.name} will be removed from your store. This cannot be undone.',
                  confirm: 'Delete product');
              if (!ok) return;
              try {
                await OwnerData.i.deleteProduct(widget.product!);
                if (context.mounted) Navigator.of(context).pop();
              } catch (e) {
                if (context.mounted) zToast(context, friendlyError(e), error: true);
              }
            }),
          ),
        ],
      ],
      floating: ZActionBar(
        child: ZButton(_edit ? 'Update product' : 'Create product', icon: LucideIcons.check, onPressed: _save),
      ),
    );
  }
}
