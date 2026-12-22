// Store owner v2 · Store setup & Location: create / edit store, category
// sheet, "Creating store..." and "Store updated" states, delete confirm and
// the select-location map.
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zing/config/env.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Modal/types.dart';

import '../kit/kit.dart';
import 'owner_data.dart';

const kStoreCategories = <(String, IconData)>[
  ('Electronics', LucideIcons.laptop),
  ('Clothing', LucideIcons.shirt),
  ('Food', LucideIcons.utensils),
  ('Sports', LucideIcons.dumbbell),
  ('Beauty', LucideIcons.sprayCan),
  ('Education', LucideIcons.graduationCap),
  ('Electrical', LucideIcons.plugZap),
  ('Kids', LucideIcons.baby),
  ('Mens', LucideIcons.user),
  ('Womens', LucideIcons.user),
  ('Phone', LucideIcons.smartphone),
];

/// "Add photo" sheet: camera or gallery. Returns the picked file.
Future<File?> pickPhoto(BuildContext context, {String title = 'Add a photo'}) async {
  final src = await showZSheet<ImageSource>(context,
      title: title,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
            ZGroup([
              ZRow(LucideIcons.camera, 'Take a photo',
                  sub: 'Use your camera', onTap: () => Navigator.pop(ctx, ImageSource.camera)),
              ZRow(LucideIcons.image, 'Choose from gallery',
                  sub: 'Pick a photo you already have', onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
            ], margin: EdgeInsets.zero),
            const SizedBox(height: 12),
            ZButton('Cancel', kind: ZBtnKind.muted, onPressed: () => Navigator.pop(ctx)),
          ]));
  if (src == null) return null;
  final x = await ImagePicker().pickImage(source: src, imageQuality: 82, maxWidth: 1600);
  return x == null ? null : File(x.path);
}

/// Blocking "Creating store..." style progress card.
void showBusy(BuildContext context, String title, String body) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final c = ZC.of(ctx);
      return PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 44, height: 44, child: CircularProgressIndicator(strokeWidth: 4, color: ZC.primary)),
              const SizedBox(height: 18),
              Text(title, style: ZT.titleS.copyWith(color: c.text)),
              const SizedBox(height: 6),
              Text(body, textAlign: TextAlign.center, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
        ),
      );
    },
  );
}

/// Dashed "add photo" box used by the store and product forms.
class PhotoBox extends StatelessWidget {
  const PhotoBox({super.key, this.file, this.url, required this.onTap, this.error, this.title = 'Add a photo', this.sub = 'Camera or gallery', this.height = 190});
  final File? file;
  final String? url, error;
  final VoidCallback onTap;
  final String title, sub;
  final double height;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final has = file != null || (url != null && url!.isNotEmpty);
    if (has) {
      return ZTap(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: height,
            child: Stack(fit: StackFit.expand, children: [
              file != null ? Image.file(file!, fit: BoxFit.cover) : ZPhoto(url!),
              Positioned(
                left: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                  child: Row(children: [
                    const Icon(LucideIcons.camera, size: 15, color: Color(0xFF0D0D15)),
                    const SizedBox(width: 6),
                    Text('Change photo', style: ZT.labelS.copyWith(color: const Color(0xFF0D0D15))),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
    }
    final bad = error != null;
    return ZTap(
      onTap: onTap,
      child: CustomPaint(
        painter: _Dashed(bad ? c.error : c.borderStrong),
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: bad ? c.errorSoft.withValues(alpha: 0.4) : c.surface, borderRadius: BorderRadius.circular(24)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ZIconTile(bad ? LucideIcons.circleAlert : LucideIcons.imagePlus,
                bg: bad ? c.errorSoft : c.primarySoft, fg: bad ? c.error : c.textBrand, size: 48),
            const SizedBox(height: 12),
            Text(error ?? title, style: ZT.labelL.copyWith(color: bad ? c.error : c.text)),
            const SizedBox(height: 4),
            Text(sub, textAlign: TextAlign.center, style: ZT.bodyS.copyWith(color: c.text3)),
          ]),
        ),
      ),
    );
  }
}

class _Dashed extends CustomPainter {
  _Dashed(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Dashed old) => old.color != color;
}

// --------------------------------------------------------------- store form

class V2StoreForm extends StatefulWidget {
  const V2StoreForm({super.key, this.store});
  final Store? store;
  @override
  State<V2StoreForm> createState() => _V2StoreFormState();
}

class _V2StoreFormState extends State<V2StoreForm> {
  late final _name = TextEditingController(text: widget.store?.name);
  late final _desc = TextEditingController(text: widget.store?.description);
  late final _phone = TextEditingController(text: widget.store?.phoneNumber ?? OwnerData.i.user?.phoneNumber);
  late final _fee = TextEditingController(
      text: (widget.store?.deliveryCost ?? 0) > 0 ? widget.store!.deliveryCost!.toStringAsFixed(0) : '');
  late String? _category = widget.store?.category;
  late GeoPoint? _loc = widget.store?.location;
  late bool _pickup = widget.store?.deliveryOptions?.contains('Store Pickup') ?? true;
  late bool _delivery = widget.store?.deliveryOptions?.contains('Home Delivery') ?? false;
  File? _photo;
  bool _tried = false;

  bool get _edit => widget.store != null;

  String? get _photoErr =>
      _tried && _photo == null && (widget.store?.imageUrl ?? '').isEmpty ? 'Please add a store photo' : null;
  String? get _nameErr => _tried && _name.text.trim().isEmpty ? 'Please enter a store name' : null;
  String? get _catErr => _tried && _category == null ? 'Please choose a category' : null;
  String? get _phoneErr =>
      _tried && _phone.text.replaceAll(RegExp(r'\D'), '').length < 9 ? 'Please enter a phone number' : null;
  String? get _locErr => _tried && _loc == null ? 'Please pick your store location' : null;
  String? get _delErr => _tried && !_pickup && !_delivery ? 'Choose at least one option' : null;

  Future<void> _save() async {
    setState(() => _tried = true);
    if ([_photoErr, _nameErr, _catErr, _phoneErr, _locErr, _delErr].any((e) => e != null)) return;
    final d = OwnerData.i;
    final u = d.user!;
    showBusy(context, _edit ? 'Saving store\u2026' : 'Creating store\u2026', 'Uploading your photo and saving details.');
    try {
      var url = widget.store?.imageUrl ?? '';
      if (_photo != null) url = await d.uploadStorePhoto(_photo!);
      final s = Store(
        id: widget.store?.id,
        phoneNumber: _phone.text.trim(),
        name: _name.text.trim(),
        description: _desc.text.trim(),
        category: _category!,
        imageUrl: url,
        products: const [],
        owner: widget.store?.owner ??
            Owner(id: u.id, name: u.name, email: u.email, phone: u.phoneNumber, profileImageUrl: u.profileImageUrl),
        location: _loc!,
        registrationsAmount: widget.store?.registrationsAmount ?? d.registrationFee,
        deliveryOptions: [if (_pickup) 'Store Pickup', if (_delivery) 'Home Delivery'],
        deliveryCost: _delivery ? double.tryParse(_fee.text.trim()) ?? 0 : 0,
      );
      await d.saveStore(s);
      if (!mounted) return;
      Navigator.of(context).pop(); // busy
      zToast(context, _edit ? 'Store updated' : 'Store created');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      zToast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await zConfirm(context,
        title: 'Delete this store?',
        body:
            'Are you sure you want to delete this store? Your products and store page will be removed. This cannot be undone.',
        confirm: 'Delete store');
    if (!ok || !mounted) return;
    showBusy(context, 'Deleting store\u2026', 'Removing your store and products.');
    try {
      await OwnerData.i.deleteStore();
      if (!mounted) return;
      Navigator.of(context).pop();
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      zToast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _pickCategory() async {
    String? pick = _category;
    final v = await showZSheet<String>(context,
        title: 'Choose a category',
        builder: (ctx) => StatefulBuilder(
              builder: (ctx, set) => Column(mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: 8, runSpacing: 10, children: [
                  for (final cat in kStoreCategories)
                    ZChip(cat.$1, icon: cat.$2, on: pick == cat.$1, onTap: () => set(() => pick = cat.$1)),
                ]),
                const SizedBox(height: 20),
                ZButton('Done', onPressed: pick == null ? null : () => Navigator.pop(ctx, pick)),
              ]),
            ));
    if (v != null) setState(() => _category = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final storeName = widget.store?.name ?? '';
    return ZHeroScaffold(
      hero: ZTopBar(
        glass: true,
        close: true,
        over: _edit ? storeName : 'Start your business',
        title: _edit ? 'Edit store' : 'Create your store',
        sub: _edit ? 'Keep your store details up to date.' : 'Tell customers about your shop.',
        bottomPad: 28,
      ),
      body: [
        ZOverline('Basic information', padding: const EdgeInsets.fromLTRB(20, 16, 20, 10)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PhotoBox(
              file: _photo,
              url: widget.store?.imageUrl,
              title: 'Add a store photo',
              error: _photoErr,
              onTap: () async {
                final f = await pickPhoto(context, title: 'Store photo');
                if (f != null) setState(() => _photo = f);
              },
            ),
            const SizedBox(height: 12),
            ZField(
                label: 'Store name',
                hint: 'e.g. TechHub Electronics',
                icon: LucideIcons.store,
                controller: _name,
                error: _nameErr,
                onChanged: (_) => _tried ? setState(() {}) : null),
            const SizedBox(height: 12),
            ZTap(
              onTap: _pickCategory,
              child: AbsorbPointer(
                child: ZField(
                  label: 'Category',
                  hint: 'Choose a category',
                  icon: LucideIcons.tag,
                  controller: TextEditingController(text: _category ?? ''),
                  error: _catErr,
                  trailing: Icon(LucideIcons.chevronDown, size: 18, color: c.text2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ZField(label: 'Description', hint: 'What do you sell?', controller: _desc, maxLines: 3),
            const SizedBox(height: 12),
            ZField(
                label: 'Phone number',
                hint: '077 123 4567',
                icon: LucideIcons.phone,
                keyboard: TextInputType.phone,
                controller: _phone,
                error: _phoneErr),
          ]),
        ),
        ZOverline('Location', padding: const EdgeInsets.fromLTRB(20, 24, 20, 10)),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(14),
          radius: 22,
          border: _locErr != null ? c.error : null,
          onTap: () async {
            final p = await Navigator.of(context)
                .push<GeoPoint>(MaterialPageRoute(builder: (_) => V2PickLocation(initial: _loc)));
            if (p != null) setState(() => _loc = p);
          },
          child: Row(children: [
            ZIconTile(LucideIcons.mapPin, bg: _locErr != null ? c.errorSoft : null, fg: _locErr != null ? c.error : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_loc == null ? 'Select store location' : 'Store location',
                    style: ZT.labelL.copyWith(color: _locErr != null ? c.error : c.text)),
                Text(
                    _loc == null
                        ? 'Customers use it for directions and distance'
                        : '${_loc!.latitude.toStringAsFixed(4)}\u00b0 N, ${_loc!.longitude.toStringAsFixed(4)}\u00b0 E',
                    style: ZT.bodyS.copyWith(color: c.text2)),
              ]),
            ),
            Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
          ]),
        ),
        ZOverline('Delivery options', padding: const EdgeInsets.fromLTRB(20, 24, 20, 10)),
        ZGroup([
          ZRow(LucideIcons.store, 'Store pickup',
              sub: 'Customers collect from your shop', toggle: _pickup, onToggle: (v) => setState(() => _pickup = v)),
          ZRow(LucideIcons.truck, 'Home delivery',
              sub: 'You deliver to the customer', toggle: _delivery, onToggle: (v) => setState(() => _delivery = v)),
        ]),
        if (_delErr != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(_delErr!, style: ZT.bodyS.copyWith(color: c.error)),
          ),
        if (_delivery)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: ZField(
                label: 'Delivery fee',
                hint: '0',
                prefixText: 'Rs ',
                keyboard: TextInputType.number,
                controller: _fee,
                icon: LucideIcons.wallet),
          ),
        if (_edit) ...[
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZButton('Delete store', kind: ZBtnKind.dangerSoft, icon: LucideIcons.trash2, onPressed: _delete),
          ),
        ],
      ],
      floating: ZActionBar(
        child: ZButton(_edit ? 'Save changes' : 'Create store', icon: LucideIcons.check, onPressed: _save),
      ),
    );
  }
}

// ------------------------------------------------------------ pick location

class V2PickLocation extends StatefulWidget {
  const V2PickLocation({super.key, this.initial});
  final GeoPoint? initial;
  @override
  State<V2PickLocation> createState() => _V2PickLocationState();
}

class _V2PickLocationState extends State<V2PickLocation> {
  late LatLng _at = widget.initial == null
      ? const LatLng(6.9271, 79.8612) // Colombo
      : LatLng(widget.initial!.latitude, widget.initial!.longitude);
  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) _locate();
  }

  Future<void> _locate() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return;
      final p = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() => _at = LatLng(p.latitude, p.longitude));
      _map?.animateCamera(CameraUpdate.newLatLngZoom(_at, 16));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: kIsWeb && Env.googleMapsApiKey.isEmpty
              // Without a key the Maps script is never loaded and the map would crash.
              ? const Center(
                  child: ZEmpty(
                    icon: LucideIcons.mapPinOff,
                    title: 'Map not available here',
                    body: 'Use the location button above, or set the location from the ZING phone app.',
                  ),
                )
              : GoogleMap(
            initialCameraPosition: CameraPosition(target: _at, zoom: 15),
            onMapCreated: (m) => _map = m,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            onTap: (p) => setState(() => _at = p),
            markers: {
              Marker(
                markerId: const MarkerId('store'),
                position: _at,
                draggable: true,
                onDragEnd: (p) => setState(() => _at = p),
              ),
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Column(children: [
              Row(children: [
                ZCircle(LucideIcons.chevronLeft, bg: c.surface, onTap: () => Navigator.pop(context)),
                Expanded(child: Center(child: Text('Select store location', style: ZT.labelL.copyWith(color: c.text)))),
                ZCircle(LucideIcons.locateFixed, bg: c.surface, tooltip: 'My location', onTap: _locate),
              ]),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: c.inverse, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(LucideIcons.info, size: 14, color: c.textInverse),
                  const SizedBox(width: 6),
                  Text('You can drag the marker to adjust the location',
                      style: ZT.labelS.copyWith(color: c.textInverse)),
                ]),
              ),
            ]),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 0,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 16),
            child: ZCard(
              padding: const EdgeInsets.all(14),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  const ZIconTile(LucideIcons.mapPin),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Selected location', style: ZT.caption.copyWith(color: c.text3)),
                      Text('${_at.latitude.toStringAsFixed(4)}\u00b0 N, ${_at.longitude.toStringAsFixed(4)}\u00b0 E',
                          style: ZT.labelL.copyWith(color: c.text)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 12),
                ZButton('Confirm location',
                    icon: LucideIcons.check,
                    onPressed: () => Navigator.pop(context, GeoPoint(_at.latitude, _at.longitude))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
