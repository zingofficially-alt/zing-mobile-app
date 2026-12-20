// Store owner v2 · Subscription & Access: the owner entry point that decides
// which screen to show (start your business, access required, renew access,
// request pending), and those screens.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/config/business_config.dart';

import '../kit/kit.dart';
import '../routes.dart';
import 'owner_data.dart';
import 'shell.dart';
import 'store_form.dart';

/// Route target for '/ownerStart' and '/storeManagement'.
class V2OwnerStart extends StatefulWidget {
  const V2OwnerStart({super.key});
  @override
  State<V2OwnerStart> createState() => _V2OwnerStartState();
}

class _V2OwnerStartState extends State<V2OwnerStart> {
  @override
  void initState() {
    super.initState();
    OwnerData.i.clear();
    OwnerData.i.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: OwnerData.i,
      child: Consumer<OwnerData>(builder: (context, d, _) {
        if (d.loading) return const V2OwnerLoading();
        if (d.error != null) {
          return ZPlainScaffold(
            child: Column(children: [
              const ZTopBar(),
              Expanded(child: V2Offline(onRetry: d.load)),
            ]),
          );
        }
        switch (d.stage) {
          case OwnerStage.signedOut:
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) Navigator.of(context).pushReplacementNamed(V2Routes.signIn);
            });
            return const V2OwnerLoading();
          case OwnerStage.notOwner:
          case OwnerStage.requestPending:
          case OwnerStage.noStore:
            return const _StartBusiness();
          case OwnerStage.needsAccess:
            return const V2AccessRequired();
          case OwnerStage.ready:
            return const V2OwnerShell();
        }
      }),
    );
  }
}

class V2OwnerLoading extends StatelessWidget {
  const V2OwnerLoading({super.key});
  @override
  Widget build(BuildContext context) => ZHeroScaffold(
        hero: const Padding(
          padding: EdgeInsets.fromLTRB(20, 6, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ZCircle(LucideIcons.chevronLeft, glass: true),
            SizedBox(height: 24),
            ZSkeleton(width: 200, height: 28),
            SizedBox(height: 12),
            ZSkeleton(height: 120, radius: 24),
          ]),
        ),
        body: [
          const SizedBox(height: 16),
          for (var i = 0; i < 4; i++)
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 12), child: ZSkeleton(height: 96, radius: 24)),
        ],
      );
}

/// "You're offline" from the owner UI states page.
class V2Offline extends StatelessWidget {
  const V2Offline({super.key, required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => ZEmpty(
        icon: LucideIcons.wifiOff,
        tone: ZC.of(context).error,
        title: 'You\u2019re offline',
        body: 'We couldn\u2019t load your store. Check your internet connection and try again.',
        button: 'Try again',
        buttonIcon: LucideIcons.refreshCw,
        onButton: onRetry,
      );
}

// ------------------------------------------------------------ start business

class _StartBusiness extends StatelessWidget {
  const _StartBusiness();
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final d = context.watch<OwnerData>();
    final stage = d.stage;
    Widget point(IconData i, ZTone t, String title, String sub) {
      final (fg, bg) = ZPill.colors(context, t);
      return ZCard(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        padding: const EdgeInsets.all(14),
        radius: 22,
        child: Row(children: [
          ZIconTile(i, bg: bg, fg: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: ZT.labelL.copyWith(color: c.text)),
              Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
        ]),
      );
    }

    String? note;
    String button = 'Create store';
    VoidCallback? onTap = () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2StoreForm()));
    if (stage == OwnerStage.requestPending) {
      note = 'Your request to open a store is with our team. We\u2019ll notify you once it\u2019s approved.';
      button = 'Request sent';
      onTap = null;
    } else if (stage == OwnerStage.notOwner) {
      note = 'Store accounts are approved by the ZING team. Contact support to open your store.';
      button = 'Contact support';
      onTap = () => Navigator.of(context).pushNamed(V2Routes.help);
    }
    return ZHeroScaffold(
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(children: [
          Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.of(context).maybePop()),
            Expanded(child: Center(child: Text('Your business', style: ZT.labelL.copyWith(color: ZC.heroText)))),
            const SizedBox(width: 44),
          ]),
          const SizedBox(height: 28),
          const _Halo(icon: LucideIcons.store),
          const SizedBox(height: 28),
          Text('Start your business', style: ZT.displayL.copyWith(color: ZC.heroText), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text('Open your shop on ZING and reach customers nearby in a few minutes.',
              textAlign: TextAlign.center, style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
        ]),
      ),
      body: [
        const SizedBox(height: 16),
        point(LucideIcons.mapPin, ZTone.brand, 'Reach nearby customers',
            'Shoppers around you find your store and products'),
        point(LucideIcons.receipt, ZTone.info, 'Manage every order', 'Pickup or home delivery, all in one place'),
        point(LucideIcons.messageCircle, ZTone.success, 'Chat with customers',
            'Answer questions and share photos instantly'),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(note, textAlign: TextAlign.center, style: ZT.bodyS.copyWith(color: c.text2)),
          ),
      ],
      floating: ZActionBar(
        child: ZButton(button, icon: LucideIcons.store, arrow: onTap != null, onPressed: onTap),
      ),
    );
  }
}

class _Halo extends StatelessWidget {
  const _Halo({required this.icon, this.warm = false});
  final IconData icon;
  final bool warm;
  @override
  Widget build(BuildContext context) => Container(
        width: 128,
        height: 128,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
          child: Icon(icon, size: 34, color: warm ? ZC.of(context).warning : ZC.primary),
        ),
      );
}

// ---------------------------------------------------------- access required

class V2AccessRequired extends StatelessWidget {
  const V2AccessRequired({super.key});
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    Widget step(int n, String t) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
              child: Text('$n', style: ZT.labelS.copyWith(color: c.textBrand)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(t, style: ZT.bodyM.copyWith(color: c.text))),
          ]),
        );
    return ZHeroScaffold(
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(children: [
          Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.of(context).maybePop()),
            const Spacer(),
            ZCircle(LucideIcons.circleHelp,
                glass: true, onTap: () => Navigator.of(context).pushNamed(V2Routes.help)),
          ]),
          const SizedBox(height: 20),
          const _Halo(icon: LucideIcons.lock, warm: true),
          const SizedBox(height: 24),
          Text('Access required', style: ZT.displayL.copyWith(color: ZC.heroText)),
          const SizedBox(height: 8),
          Text(
              'Your store access is not approved yet or has expired, so customers cannot see your store.',
              textAlign: TextAlign.center,
              style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
        ]),
      ),
      body: [
        const SizedBox(height: 16),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('What to do next', style: ZT.titleS.copyWith(color: c.text)),
            step(1, 'Pay the access fee to the ZING bank account'),
            step(2, 'Upload a photo of the payment receipt'),
            step(3, 'Your store goes live again once approved'),
          ]),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            ZButton('Renew access',
                icon: LucideIcons.refreshCw,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const V2RenewAccess()))),
            const SizedBox(height: 10),
            ZButton('Contact support',
                kind: ZBtnKind.outline,
                icon: LucideIcons.headphones,
                onPressed: () => Navigator.of(context).pushNamed(V2Routes.help)),
          ]),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- renew access

class V2RenewAccess extends StatelessWidget {
  const V2RenewAccess({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final d = OwnerData.i;
    final hidden = d.store != null && !(d.store!.isActive);
    final expired = (d.daysLeft ?? 0) <= 0;
    Widget copyRow(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k, style: ZT.caption.copyWith(color: c.text3)),
                const SizedBox(height: 2),
                Text(v, style: ZT.labelL.copyWith(color: c.text)),
              ]),
            ),
            ZCircle(LucideIcons.copy, size: 36, iconSize: 16, bg: c.surface2, tooltip: 'Copy', onTap: () {
              Clipboard.setData(ClipboardData(text: v));
              zToast(context, '$k copied');
            }),
          ]),
        );
    final wa = BusinessConfig.supportWhatsAppDisplay.replaceAll(RegExp(r'[^0-9]'), '');
    return ZHeroScaffold(
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ZCircle(LucideIcons.x, glass: true, onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(height: 28),
          Text('RENEW ACCESS', style: ZT.overline.copyWith(color: c.heroTextMuted)),
          const SizedBox(height: 6),
          Text(expired ? 'Access expired' : 'Renew access', style: ZT.displayL.copyWith(color: ZC.heroText)),
          const SizedBox(height: 8),
          Text(
              'Transfer ${d.registrationFee > 0 ? rs(d.registrationFee) : 'the access fee'} to the account below to '
              '${expired ? 'renew' : 'extend'} access.${hidden ? ' Your store is hidden from customers until then.' : ''}',
              style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
          if (hidden) ...[
            const SizedBox(height: 12),
            const ZPill('Store hidden', tone: ZTone.error, solidBg: true),
          ],
        ]),
      ),
      body: [
        const SizedBox(height: 16),
        ZCard(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const ZIconTile(LucideIcons.landmark),
              const SizedBox(width: 12),
              Text('Payment details', style: ZT.titleS.copyWith(color: c.text)),
            ]),
            const SizedBox(height: 8),
            copyRow('Bank name', BusinessConfig.bankName),
            copyRow('Account name', BusinessConfig.bankAccountName),
            copyRow('Account number', BusinessConfig.bankAccountNumber),
            copyRow('Branch', BusinessConfig.bankBranch),
            if (d.registrationFee > 0) copyRow('Amount', d.registrationFee.toStringAsFixed(0)),
          ]),
        ),
        const _ReceiptCard(),
        const ZSection('Contact support', top: 24),
        ZGroup([
          ZRow(LucideIcons.messageCircle, 'WhatsApp support', sub: BusinessConfig.supportWhatsAppDisplay,
              onTap: () => launchUrl(
                  Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent('Payment receipt for ${d.store?.name ?? 'my store'}')}'),
                  mode: LaunchMode.externalApplication)),
          ZRow(LucideIcons.mail, 'Email support', sub: BusinessConfig.supportEmail,
              onTap: () => launchUrl(Uri.parse(
                  'mailto:${BusinessConfig.supportEmail}?subject=${Uri.encodeComponent('Store access payment')}'))),
          ZRow(LucideIcons.phone, 'Call support', sub: BusinessConfig.supportPhoneDisplay,
              onTap: () => launchUrl(Uri.parse('tel:${BusinessConfig.supportPhoneDisplay.replaceAll(' ', '')}'))),
        ]),
      ],
    );
  }
}

// ------------------------------------------------------------ receipt upload

/// Upload the transfer receipt from the phone. Shows the state of the last
/// receipt: waiting for a check, or rejected with the admin's reason.
class _ReceiptCard extends StatefulWidget {
  const _ReceiptCard();
  @override
  State<_ReceiptCard> createState() => _ReceiptCardState();
}

class _ReceiptCardState extends State<_ReceiptCard> {
  File? _photo;
  bool _busy = false;
  String? _err;

  Future<void> _pick() async {
    final f = await pickPhoto(context, title: 'Add your receipt');
    if (f != null) setState(() => _photo = f);
  }

  Future<void> _send() async {
    final f = _photo;
    if (f == null) {
      setState(() => _err = 'Add a photo of the receipt first.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await OwnerData.i.sendReceipt(f);
      if (!mounted) return;
      setState(() => _photo = null);
      zToast(context, 'Receipt sent. We\u2019ll let you know once it\u2019s checked.');
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final r = OwnerData.i.receipt;
    Widget banner(IconData icon, Color fg, Color bg, String text) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: ZT.bodyS.copyWith(color: fg))),
          ]),
        );
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const ZIconTile(LucideIcons.fileText),
          const SizedBox(width: 12),
          Expanded(child: Text('Payment receipt', style: ZT.titleS.copyWith(color: c.text))),
          if (r != null && r.pending) const ZPill('Being checked', tone: ZTone.warning),
        ]),
        const SizedBox(height: 12),
        if (r != null && r.pending)
          banner(LucideIcons.clock, c.info, c.infoSoft,
              'We got your receipt on ${dayMonthYearShort(r.at)}. Your store turns on as soon as an admin approves it.')
        else ...[
          if (r != null && r.rejected) ...[
            banner(LucideIcons.circleAlert, c.error, c.errorSoft,
                'Your last receipt was not accepted${r.reason != null && r.reason!.isNotEmpty ? ': ${r.reason}' : '.'} Please send a clearer photo or the right receipt.'),
            const SizedBox(height: 12),
          ],
          PhotoBox(
            file: _photo,
            onTap: _pick,
            title: 'Add a photo of the receipt',
            sub: 'Camera or gallery',
            height: 160,
          ),
          if (_err != null) ...[
            const SizedBox(height: 8),
            Text(_err!, style: ZT.bodyS.copyWith(color: c.error)),
          ],
          const SizedBox(height: 12),
          ZButton('Send receipt', icon: LucideIcons.send, loading: _busy, onPressed: _busy ? null : _send),
        ],
      ]),
    );
  }
}

String dayMonthYearShort(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}
