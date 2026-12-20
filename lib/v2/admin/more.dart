// Admin v2 · More, Offers & Ads, Fee & Notifications: the More tools page,
// offer and advertisement lists and editors (with home preview), and the
// registration fee editor.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/Service/AdvertisementProvider.dart';
import 'package:zing/Service/OfferProvider.dart';
import 'package:zing/Service/SettingProvider.dart';
import 'package:zing/Service/StorageService.dart';

import '../customer/inbox.dart';
import '../kit/kit.dart';
import '../owner/store_form.dart' show pickPhoto, PhotoBox;
import '../routes.dart';
import 'admin_data.dart';
import 'receipts.dart';
import 'shell.dart';
import 'users.dart';

SupabaseClient get _db => Supabase.instance.client;

class V2AdminMore extends StatelessWidget {
  const V2AdminMore({super.key});
  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final offers = context.watch<OfferProvider>().offers.length;
    final ads = context.watch<AdvertisementProvider>().advertisements.length;
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ZHeroScaffold(
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AdminHeader(),
        const AdminTitle(
            over: '', title: 'More tools', sub: 'Marketing, accounts, fees and updates for the whole marketplace.'),
        const SizedBox(height: 40),
      ]),
      body: [
        const ZSection('Marketing', top: 16),
        ZGroup([
          ZRow(LucideIcons.badgePercent, 'Offers',
              sub: 'Banners on the customer Home screen',
              trailing: Row(children: [ZPill('$offers live', tone: ZTone.success, dot: false), const SizedBox(width: 4)]),
              chevron: true,
              onTap: () => push(const V2AdminOffers())),
          ZRow(LucideIcons.megaphone, 'Advertisements',
              sub: 'Store ads between Home sections',
              trailing: Row(children: [ZPill('$ads running', tone: ZTone.info, dot: false), const SizedBox(width: 4)]),
              onTap: () => push(const V2AdminAds())),
        ]),
        const ZSection('Accounts & money'),
        ZGroup([
          ZRow(LucideIcons.userPlus, 'Add account', sub: 'Admin, store owner or user', onTap: () => push(const V2AddAccount())),
          ZRow(LucideIcons.fileText, 'Payment receipts',
              sub: 'Bank transfers sent by store owners',
              trailing: d.pendingReceipts.isEmpty
                  ? null
                  : Row(children: [
                      ZPill('${d.pendingReceipts.length} to check', tone: ZTone.warning, dot: false),
                      const SizedBox(width: 4)
                    ]),
              onTap: () => push(const V2AdminReceipts())),
          ZRow(LucideIcons.banknote, 'Registration fee',
              sub: 'Paid by new store owners', value: rs(d.fee), onTap: () => push(const V2RegistrationFee())),
        ]),
        const ZSection('Updates'),
        ZGroup([
          ZRow(LucideIcons.bell, 'Notifications',
              sub: 'Sign-ups, owner requests, receipts and daily summary', onTap: () => push(const V2Notifications())),
        ]),
        const ZSection('Leave admin'),
        ZGroup([
          ZRow(LucideIcons.shoppingBag, 'Back to shopping',
              onTap: () => Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false)),
          ZRow(LucideIcons.logOut, 'Sign out', danger: true, chevron: false, onTap: () async {
            await _db.auth.signOut();
            if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
          }),
        ]),
      ],
    );
  }
}

// --------------------------------------------------------------- preview

/// How a banner looks on the customer Home screen.
class _Preview extends StatelessWidget {
  const _Preview({required this.text, this.file, this.url, this.ad = false});
  final String text;
  final File? file;
  final String? url;
  final bool ad;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final img = file != null
        ? Image.file(file!, fit: BoxFit.cover)
        : (url != null && url!.isNotEmpty ? ZPhoto(url!) : const Icon(LucideIcons.image, color: Colors.white70));
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(28)),
      child: Container(
        height: 150,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ad ? c.inverse : ZC.primary,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
                child: Text(ad ? 'AD' : 'LIMITED OFFER', style: ZT.micro.copyWith(color: Colors.white)),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(text.isEmpty ? (ad ? 'Your ad text' : 'Your offer headline') : text,
                    maxLines: 3, overflow: TextOverflow.ellipsis, style: ZT.titleS.copyWith(color: Colors.white)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                child: Text(ad ? 'Visit store' : 'Shop now', style: ZT.labelS.copyWith(color: ZC.primary)),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          ClipRRect(borderRadius: BorderRadius.circular(16), child: SizedBox(width: 96, height: 96, child: img)),
        ]),
      ),
    );
  }
}

// ----------------------------------------------------------------- offers

class V2AdminOffers extends StatelessWidget {
  const V2AdminOffers({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<OfferProvider>();
    final c = ZC.of(context);
    void edit([Offer? o]) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2OfferEditor(offer: o)));
    return ZHeroScaffold(
      onRefresh: p.fetchOffers,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ZTopBar(glass: true, over: 'Marketing', title: 'Offers', sub: 'Banners at the top of the customer Home screen.', bottomPad: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          child: ZButton('New offer', kind: ZBtnKind.white, icon: LucideIcons.plus, onPressed: () => edit()),
        ),
      ]),
      body: [
        if (p.offers.isEmpty)
          ZEmpty(
            icon: LucideIcons.badgePercent,
            title: 'No offers yet',
            body: 'Offers appear as banners on the customer Home. Add one to promote a sale.',
            button: 'Create offer',
            buttonIcon: LucideIcons.plus,
            onButton: () => edit(),
          )
        else ...[
          const ZSection('Live on Home', sub: 'Shown in this order', top: 16),
          for (final o in p.offers)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(children: [
                GestureDetector(onTap: () => edit(o), child: _Preview(text: o.text, url: o.imageUrl)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Row(children: [
                    Expanded(
                        child: Text(o.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelM.copyWith(color: c.text))),
                    ZLink('Edit', onTap: () => edit(o)),
                  ]),
                ),
              ]),
            ),
        ],
      ],
    );
  }
}

class V2OfferEditor extends StatefulWidget {
  const V2OfferEditor({super.key, this.offer});
  final Offer? offer;
  @override
  State<V2OfferEditor> createState() => _V2OfferEditorState();
}

class _V2OfferEditorState extends State<V2OfferEditor> {
  late final _text = TextEditingController(text: widget.offer?.text);
  File? _photo;
  bool _busy = false, _tried = false;
  String? _imgErr;

  Future<void> _publish() async {
    setState(() => _tried = true);
    if (_text.text.trim().isEmpty) return;
    if (_photo != null && await _photo!.length() > 5 * 1024 * 1024) {
      setState(() => _imgErr = 'Image is too large');
      return;
    }
    setState(() => _busy = true);
    try {
      var id = widget.offer?.id;
      if (id == null) {
        final row = await _db.from('offers').insert({'text': _text.text.trim(), 'image_url': ''}).select().single();
        id = row['id'] as String;
      } else {
        await _db.from('offers').update({'text': _text.text.trim()}).eq('id', id);
      }
      if (_photo != null) {
        final url = await StorageService.uploadFile(Buckets.banners, 'offers/$id.jpg', _photo!);
        await _db.from('offers').update({'image_url': url}).eq('id', id);
      }
      if (!mounted) return;
      await context.read<OfferProvider>().fetchOffers();
      if (!mounted) return;
      Navigator.pop(context);
      zToast(context, widget.offer == null ? 'Offer published' : 'Offer updated');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await zConfirm(context,
        title: 'Delete this offer?',
        body: '\u201c${widget.offer!.text}\u201d comes off the Home screen right away. This can\u2019t be undone.',
        confirm: 'Delete offer',
        cancel: 'Keep it');
    if (!ok || !mounted) return;
    try {
      await _db.from('offers').delete().eq('id', widget.offer!.id);
      if (!mounted) return;
      await context.read<OfferProvider>().fetchOffers();
      if (!mounted) return;
      Navigator.pop(context);
      zToast(context, 'Offer deleted');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.offer != null;
    return ZHeroScaffold(
      hero: ZTopBar(
        glass: true,
        close: true,
        over: 'Marketing',
        title: editing ? 'Edit offer' : 'New offer',
        sub: 'Appears in the banner carousel on the customer Home.',
        actions: [if (editing) ZCircle(LucideIcons.trash2, glass: true, tooltip: 'Delete', onTap: _delete)],
        bottomPad: 36,
      ),
      floating: ZActionBar(
        child: ZButton(editing ? 'Save offer' : 'Publish offer', loading: _busy, onPressed: _busy ? null : _publish),
      ),
      body: [
        const ZSection('Home preview', sub: 'How shoppers will see it', top: 16),
        _Preview(text: _text.text, file: _photo, url: widget.offer?.imageUrl),
        const ZSection('Details'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            PhotoBox(
              file: _photo,
              url: widget.offer?.imageUrl,
              title: 'Add an image',
              sub: 'JPG or PNG, up to 5 MB',
              error: _imgErr,
              height: 150,
              onTap: () async {
                final f = await pickPhoto(context, title: 'Offer image');
                if (f != null) {
                  setState(() {
                    _photo = f;
                    _imgErr = null;
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            ZField(
              label: 'Headline',
              hint: 'Up to 40% off premium audio',
              controller: _text,
              maxLines: 2,
              error: _tried && _text.text.trim().isEmpty ? 'Write a headline' : null,
              onChanged: (_) => setState(() {}),
            ),
          ]),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------- ads

class V2AdminAds extends StatelessWidget {
  const V2AdminAds({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.watch<AdvertisementProvider>();
    final c = ZC.of(context);
    void add() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2AdEditor()));
    return ZHeroScaffold(
      onRefresh: p.fetchAdvertisements,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ZTopBar(
            glass: true,
            over: 'Marketing',
            title: 'Advertisements',
            sub: 'Store ads shown between sections on the customer Home.',
            bottomPad: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          child: ZButton('New ad', kind: ZBtnKind.white, icon: LucideIcons.plus, onPressed: add),
        ),
      ]),
      body: [
        if (p.advertisements.isEmpty)
          ZEmpty(
              icon: LucideIcons.megaphone,
              title: 'No ads running',
              body: 'Ads show between sections on the customer Home.',
              button: 'Create ad',
              onButton: add)
        else ...[
          const ZSection('Running', top: 16),
          for (final a in p.advertisements)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(children: [
                _Preview(text: a.description, url: a.imageUrl, ad: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Row(children: [
                    Expanded(
                        child: Text(a.description,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.labelM.copyWith(color: c.text))),
                    ZLink('Remove', color: c.error, onTap: () async {
                      final ok = await zConfirm(context,
                          title: 'Remove this ad?', body: 'It comes off the Home screen right away.', confirm: 'Remove ad');
                      if (!ok) return;
                      try {
                        await _db.from('advertisements').delete().eq('image_url', a.imageUrl);
                        await p.fetchAdvertisements();
                      } catch (e) {
                        if (context.mounted) zToast(context, friendlyError(e), error: true);
                      }
                    }),
                  ]),
                ),
              ]),
            ),
        ],
      ],
    );
  }
}

class V2AdEditor extends StatefulWidget {
  const V2AdEditor({super.key});
  @override
  State<V2AdEditor> createState() => _V2AdEditorState();
}

class _V2AdEditorState extends State<V2AdEditor> {
  final _text = TextEditingController();
  File? _photo;
  bool _busy = false, _tried = false;

  Future<void> _publish() async {
    setState(() => _tried = true);
    if (_text.text.trim().isEmpty || _photo == null) return;
    setState(() => _busy = true);
    try {
      final url = await StorageService.uploadFile(
          Buckets.banners, 'advertisements/${DateTime.now().millisecondsSinceEpoch}.jpg', _photo!);
      await _db.from('advertisements').insert({'image_url': url, 'description': _text.text.trim()});
      if (!mounted) return;
      await context.read<AdvertisementProvider>().fetchAdvertisements();
      if (!mounted) return;
      Navigator.pop(context);
      zToast(context, 'Ad published');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ZHeroScaffold(
      hero: const ZTopBar(
        glass: true,
        close: true,
        over: 'Marketing',
        title: 'New advertisement',
        sub: 'Appears between sections on the customer Home.',
        bottomPad: 36,
      ),
      floating: ZActionBar(child: ZButton('Publish ad', loading: _busy, onPressed: _busy ? null : _publish)),
      body: [
        const ZSection('Home preview', sub: 'How shoppers will see it', top: 16),
        _Preview(text: _text.text, file: _photo, ad: true),
        const ZSection('Details'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            PhotoBox(
              file: _photo,
              title: 'Add an image',
              sub: 'JPG or PNG',
              error: _tried && _photo == null ? 'Add an image' : null,
              height: 150,
              onTap: () async {
                final f = await pickPhoto(context, title: 'Ad image');
                if (f != null) setState(() => _photo = f);
              },
            ),
            const SizedBox(height: 12),
            ZField(
              label: 'Ad text',
              hint: 'Smart home week: extra 15% off',
              controller: _text,
              maxLines: 2,
              error: _tried && _text.text.trim().isEmpty ? 'Write the ad text' : null,
              onChanged: (_) => setState(() {}),
            ),
          ]),
        ),
      ],
    );
  }
}

// -------------------------------------------------------- registration fee

class V2RegistrationFee extends StatefulWidget {
  const V2RegistrationFee({super.key});
  @override
  State<V2RegistrationFee> createState() => _V2RegistrationFeeState();
}

class _V2RegistrationFeeState extends State<V2RegistrationFee> {
  final _amount = TextEditingController();
  String? _err;
  bool _busy = false;

  Future<void> _save() async {
    final d = AdminData.i;
    final v = double.tryParse(_amount.text.trim());
    if (v == null || v < 100 || v > 100000) {
      setState(() => _err = 'Enter an amount between Rs 100 and Rs 100,000');
      return;
    }
    setState(() => _err = null);
    final ok = await zConfirm(context,
        icon: LucideIcons.banknote,
        tone: ZTone.brand,
        danger: false,
        title: 'Change the fee to ${rs(v)}?',
        body:
            'Store owners will pay ${rs(v)} for each 30 days from now on. Past payments and owners who already paid keep their access.',
        confirm: 'Yes, change fee');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await d.setFee(v);
      if (!mounted) return;
      context.read<SettingsProvider>().fetchGlobalRegistrationAmount();
      _amount.clear();
      zToast(context, 'Registration fee is now ${rs(v)}');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final c = ZC.of(context);
    return ZHeroScaffold(
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ZTopBar(
          glass: true,
          over: 'Settings',
          title: 'Registration fee',
          sub: 'What store owners pay to open and keep their store. Each payment gives 30 days of access.',
          bottomPad: 14,
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('CURRENT FEE', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(rs(d.fee), style: ZT.displayL.copyWith(color: ZC.heroText)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('per 30 days', style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
              ),
            ]),
          ]),
        ),
      ]),
      floating: ZActionBar(child: ZButton('Save new fee', loading: _busy, onPressed: _busy ? null : _save)),
      body: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ZField(
              label: 'New fee in rupees',
              hint: '3000',
              prefixText: 'Rs ',
              keyboard: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              controller: _amount,
              error: _err,
              help: _err == null ? 'Between Rs 100 and Rs 100,000' : null,
              onChanged: (_) => setState(() => _err = null),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final v in [2000, 2500, 3000, 5000])
                ZChip(rs(v),
                    on: _amount.text == '$v', onTap: () => setState(() => _amount.text = '$v')),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(18)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(LucideIcons.info, size: 16, color: c.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      'The new fee applies to payments made after you save. Owners who already paid keep their access until it runs out.',
                      style: ZT.bodyS.copyWith(color: c.info)),
                ),
              ]),
            ),
          ]),
        ),
      ],
    );
  }
}
