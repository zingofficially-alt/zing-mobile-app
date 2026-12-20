// Customer v2 · Profile & Settings: profile (signed in / guest, with the
// business and admin entry cards), settings, edit profile + photo sheet,
// change password, change email and delete account.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/ApiClient.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/NotificationProvider.dart';
import 'package:zing/Service/OrderProvider.dart';
import 'package:zing/Service/PushService.dart';
import 'package:zing/Service/StorageService.dart';
import 'package:zing/Service/ThemeProvider.dart';

import '../kit/kit.dart';
import '../routes.dart';
import 'common.dart';
import 'inbox.dart';

class V2Profile extends StatefulWidget {
  const V2Profile({super.key});
  @override
  State<V2Profile> createState() => _V2ProfileState();
}

class _V2ProfileState extends State<V2Profile> {
  List<Orders> _orders = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final u = context.read<CustomUserProvider>().user;
    if (u == null) return;
    final l = await context.read<OrderProvider>().fetchUserOrdersAcrossStores(u.id);
    if (mounted) setState(() => _orders = l);
  }

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _signOut() async {
    final ok = await zConfirm(context,
        icon: LucideIcons.logOut,
        tone: ZTone.brand,
        title: 'Sign out?',
        body: 'You can sign back in any time. Your bag and orders stay saved.',
        confirm: 'Sign out',
        danger: false);
    if (!ok || !mounted) return;
    await context.read<CustomUserProvider>().signOut();
    if (mounted) Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final u = context.watch<CustomUserProvider>().user;
    final theme = context.watch<ThemeProvider>();
    final unread = context.watch<NotificationProvider>().unreadCount;

    if (u == null) {
      return ZHeroScaffold(
        hero: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ACCOUNT', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const SizedBox(height: 6),
            Text('Profile', style: ZT.displayXL.copyWith(color: Colors.white)),
          ]),
        ),
        body: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: ZCard(
              child: Column(children: [
                const ZEmpty(
                    icon: LucideIcons.logIn,
                    title: 'Sign in to ZING',
                    body: 'Save favourite shops, track orders and chat with stores.',
                    top: 8),
                ZButton('Sign in', onPressed: () => Navigator.of(context).pushNamed(V2Routes.signIn)),
                const SizedBox(height: 10),
                ZButton('Create an account',
                    kind: ZBtnKind.muted, onPressed: () => Navigator.of(context).pushNamed(V2Routes.signUp)),
              ]),
            ),
          ),
          const ZOverline('App'),
          ZGroup([
            ZRow(LucideIcons.moon, 'Dark mode',
                sub: 'Use the dark theme', toggle: theme.isDarkMode, onToggle: theme.toggleTheme),
            ZRow(LucideIcons.circleHelp, 'Help & support', onTap: () => _push(const V2Help())),
            ZRow(LucideIcons.shieldCheck, 'Privacy policy', onTap: () => _push(const V2Help())),
          ]),
        ],
      );
    }

    final inProgress = _orders.where((o) => !OrderStatus.isFinal(o.status)).length;
    final favs = u.favorites?.length ?? 0;
    final isOwner = u.role == 'Owner';
    final isAdmin = u.role == 'Admin';

    Widget stat(IconData i, String n, String l, VoidCallback onTap) => Expanded(
          child: ZTap(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(i, size: 18, color: Colors.white),
                const SizedBox(height: 8),
                Text(n, style: ZT.titleM.copyWith(color: Colors.white)),
                Text(l, style: ZT.caption.copyWith(color: c.heroTextMuted)),
              ]),
            ),
          ),
        );

    return ZHeroScaffold(
      onRefresh: _load,
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('HI, ${u.name.split(' ').first.toUpperCase()}', style: ZT.overline.copyWith(color: c.heroTextMuted)),
            const Spacer(),
            ZButton('Edit profile',
                kind: ZBtnKind.glass,
                small: true,
                expand: false,
                icon: LucideIcons.pencil,
                onPressed: () => _push(const V2EditProfile())),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            ZAvatar(name: u.name, url: u.profileImageUrl, size: 76, ring: true, color: ZC.secondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name.isEmpty ? 'Your name' : u.name, style: ZT.titleL.copyWith(color: Colors.white)),
                if (u.email.isNotEmpty) Text(u.email, style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
                if (u.phoneNumber.isNotEmpty) Text(u.phoneNumber, style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            stat(LucideIcons.package, '${_orders.length}', 'Orders', () => BagTabRequest.i.open(3)),
            const SizedBox(width: 10),
            stat(LucideIcons.heart, '$favs', 'Favourites', () => _push(const V2Favourites())),
            const SizedBox(width: 10),
            stat(LucideIcons.truck, '$inProgress', 'In progress', () => BagTabRequest.i.open(3)),
          ]),
        ]),
      ),
      body: [
        if (isOwner || u.ownerRequested || isAdmin)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: _EntryCard(
              over: isAdmin ? 'ZING admin' : 'Your business',
              title: isAdmin
                  ? 'Open the admin panel'
                  : (u.store != null ? 'Manage ${u.store!.name}' : (isOwner ? 'Set up your store' : 'Store request pending')),
              icon: isAdmin ? LucideIcons.shieldCheck : LucideIcons.briefcase,
              onTap: () => Navigator.of(context).pushNamed(isAdmin
                  ? V2Routes.admin
                  : (isOwner && u.storeAccess ? V2Routes.owner : V2Routes.ownerStart)),
            ),
          ),
        const ZOverline('Account'),
        ZGroup([
          ZRow(LucideIcons.heart, 'Favourite stores', value: '$favs', onTap: () => _push(const V2Favourites())),
          ZRow(LucideIcons.history, 'Payment history', onTap: () => _push(const V2PaymentHistory())),
          ZRow(LucideIcons.bell, 'Notifications',
              trailing: unread > 0
                  ? Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Text('$unread new', style: ZT.labelM.copyWith(color: ZC.secondary)),
                    )
                  : null,
              onTap: () => _push(const V2Notifications())),
          ZRow(LucideIcons.messageCircle, 'Messages', onTap: () => _push(const V2Messages())),
        ]),
        const ZOverline('More'),
        ZGroup([
          ZRow(LucideIcons.circleHelp, 'Help & support', onTap: () => _push(const V2Help())),
          ZRow(LucideIcons.settings, 'Settings', onTap: () => _push(const V2Settings())),
          ZRow(LucideIcons.logOut, 'Sign out', danger: true, chevron: false, onTap: _signOut),
        ]),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.over, required this.title, required this.icon, required this.onTap});
  final String over, title;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ZTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF101018), Color(0xFF3634A3), Color(0xFFFF2D55)], stops: [0, 0.7, 1.2]),
        ),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: ZC.primary, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, size: 22, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(over, style: ZT.caption.copyWith(color: c.heroTextMuted)),
              Text(title, style: ZT.titleS.copyWith(color: Colors.white)),
            ]),
          ),
          const Icon(LucideIcons.arrowRight, size: 20, color: Colors.white),
        ]),
      ),
    );
  }
}

// ===================================================================== settings

class V2Settings extends StatefulWidget {
  const V2Settings({super.key});
  @override
  State<V2Settings> createState() => _V2SettingsState();
}

class _V2SettingsState extends State<V2Settings> {
  bool _push = true;

  @override
  void initState() {
    super.initState();
    PushService.isEnabled().then((v) => mounted ? setState(() => _push = v) : null);
  }

  Future<void> _delete() async {
    final u = context.read<CustomUserProvider>().user;
    if (u == null) return;
    final ok = await zConfirm(context,
        title: 'Delete your account?',
        body: 'This permanently removes your profile, orders and favourites. You can\u2019t undo this.',
        confirm: 'Delete account');
    if (!ok || !mounted) return;
    try {
      await ApiClient.delete('/users/${u.id}');
      if (!mounted) return;
      await context.read<CustomUserProvider>().signOut();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(V2Routes.home, (_) => false);
      zToast(context, 'Your account was deleted');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = context.watch<CustomUserProvider>().user;
    final theme = context.watch<ThemeProvider>();
    void push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ZPlainScaffold(
      child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        const ZTopBar(title: 'Settings'),
        const ZOverline('Preferences', padding: EdgeInsets.fromLTRB(20, 8, 20, 10)),
        ZGroup([
          ZRow(LucideIcons.bell, 'Notifications',
              sub: 'Order updates and messages',
              toggle: _push,
              onToggle: (v) async {
                setState(() => _push = v);
                await PushService.setEnabled(v);
              }),
          ZRow(LucideIcons.moon, 'Dark mode',
              sub: theme.isDarkMode ? 'On' : 'Off', toggle: theme.isDarkMode, onToggle: theme.toggleTheme),
        ]),
        if (u != null) ...[
          const ZOverline('Account'),
          ZGroup([
            ZRow(LucideIcons.mail, 'Change email',
                sub: u.email.isEmpty ? 'Add an email' : u.email, onTap: () => push(const V2ChangeEmail())),
            ZRow(LucideIcons.lock, 'Change password', onTap: () => push(const V2ChangePassword())),
          ]),
        ],
        const ZOverline('About'),
        ZGroup([
          ZRow(LucideIcons.share2, 'Share app', onTap: () => Share.share('Shop local with ZING')),
          ZRow(LucideIcons.info, 'About us', onTap: () => push(const V2Help())),
          ZRow(LucideIcons.shield, 'Privacy policy',
              onTap: () => launchUrl(Uri.parse('https://zingmarketingmastery.com/privacy'),
                  mode: LaunchMode.externalApplication)),
        ]),
        if (u != null) ...[
          const SizedBox(height: 20),
          ZGroup([
            ZRow(LucideIcons.trash2, 'Delete account', danger: true, chevron: false, onTap: _delete),
          ]),
        ],
      ]),
    );
  }
}

// ================================================================= edit profile

class V2EditProfile extends StatefulWidget {
  const V2EditProfile({super.key});
  @override
  State<V2EditProfile> createState() => _V2EditProfileState();
}

class _V2EditProfileState extends State<V2EditProfile> {
  late final CustomUser _u = context.read<CustomUserProvider>().user!;
  late final _name = TextEditingController(text: _u.name);
  late final _phone = TextEditingController(text: _u.phoneNumber);
  late final _address = TextEditingController(text: _u.address);
  File? _photo;
  bool _removePhoto = false, _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _photoSheet() async {
    final c = ZC.of(context);
    final pick = await showZSheet<String>(context, title: 'Profile photo', builder: (ctx) {
      Widget opt(IconData i, String t, String v, {bool danger = false}) => InkWell(
            onTap: () => Navigator.pop(ctx, v),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                ZIconTile(i, size: 40, bg: danger ? c.errorSoft : c.primarySoft, fg: danger ? c.error : c.textBrand),
                const SizedBox(width: 14),
                Text(t, style: ZT.labelL.copyWith(color: danger ? c.error : c.text)),
              ]),
            ),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        opt(LucideIcons.camera, 'Take photo', 'camera'),
        opt(LucideIcons.image, 'Choose from library', 'gallery'),
        if (_u.profileImageUrl.isNotEmpty || _photo != null) opt(LucideIcons.trash2, 'Remove photo', 'remove', danger: true),
        const SizedBox(height: 10),
        ZButton('Cancel', kind: ZBtnKind.muted, onPressed: () => Navigator.pop(ctx)),
      ]);
    });
    if (pick == null) return;
    if (pick == 'remove') {
      setState(() {
        _photo = null;
        _removePhoto = true;
      });
      return;
    }
    final x = await ImagePicker().pickImage(
        source: pick == 'camera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (x != null) {
      setState(() {
        _photo = File(x.path);
        _removePhoto = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final users = context.read<CustomUserProvider>();
    try {
      if (_photo != null) {
        final url = await StorageService.uploadFile(Buckets.profile, '${_u.id}/profile.jpg', _photo!);
        _u.profileImageUrl = '$url?v=${DateTime.now().millisecondsSinceEpoch}';
      } else if (_removePhoto) {
        _u.profileImageUrl = '';
      }
      _u.name = _name.text.trim();
      _u.phoneNumber = _phone.text.trim();
      _u.address = _address.text.trim();
      await users.saveUserDetails(_u);
      if (!mounted) return;
      zToast(context, 'Profile saved');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ZPlainScaffold(
      floating: ZActionBar(child: ZButton('Save changes', loading: _busy, onPressed: _save)),
      child: ListView(padding: const EdgeInsets.only(bottom: 140), children: [
        const ZTopBar(title: 'Edit profile'),
        Center(
          child: GestureDetector(
            onTap: _photoSheet,
            child: Column(children: [
              Stack(children: [
                _photo != null
                    ? ClipOval(child: Image.file(_photo!, width: 110, height: 110, fit: BoxFit.cover))
                    : ZAvatar(name: _u.name, url: _removePhoto ? null : _u.profileImageUrl, size: 110, color: ZC.secondary),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        color: ZC.primary, shape: BoxShape.circle, border: Border.all(color: c.canvas, width: 3)),
                    child: const Icon(LucideIcons.camera, size: 18, color: Colors.white),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Text('Change photo', style: ZT.labelM.copyWith(color: c.textBrand)),
            ]),
          ),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            ZField(label: 'Full name', icon: LucideIcons.user, controller: _name),
            const SizedBox(height: 12),
            ZField(label: 'Email', icon: LucideIcons.mail, controller: TextEditingController(text: _u.email), enabled: false),
            const SizedBox(height: 12),
            ZField(label: 'Phone', icon: LucideIcons.phone, controller: _phone, keyboard: TextInputType.phone),
            const SizedBox(height: 12),
            ZField(label: 'Delivery address', icon: LucideIcons.mapPin, controller: _address, maxLines: 3),
          ]),
        ),
      ]),
    );
  }
}

// ============================================================ password & email

class V2ChangePassword extends StatefulWidget {
  const V2ChangePassword({super.key});
  @override
  State<V2ChangePassword> createState() => _V2ChangePasswordState();
}

class _V2ChangePasswordState extends State<V2ChangePassword> {
  final _cur = TextEditingController(), _new = TextEditingController(), _conf = TextEditingController();
  String? _curErr, _newErr, _confErr;
  bool _busy = false;

  Future<void> _save() async {
    setState(() {
      _curErr = null;
      _newErr = _new.text.length < 8 ? 'Use at least 8 characters' : null;
      _confErr = _new.text != _conf.text ? 'Passwords don\u2019t match' : null;
    });
    if (_newErr != null || _confErr != null) return;
    final auth = Supabase.instance.client.auth;
    final email = auth.currentUser?.email ?? '';
    setState(() => _busy = true);
    try {
      if (email.isNotEmpty) {
        try {
          await auth.signInWithPassword(email: email, password: _cur.text);
        } on AuthException {
          setState(() => _curErr = 'That\u2019s not your current password');
          return;
        }
      }
      await auth.updateUser(UserAttributes(password: _new.text));
      if (!mounted) return;
      zToast(context, 'Password updated');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ZPlainScaffold(
        floating: ZActionBar(child: ZButton('Update password', loading: _busy, onPressed: _save)),
        child: ListView(padding: const EdgeInsets.only(bottom: 140), children: [
          const ZTopBar(
              title: 'Change password', sub: 'Use at least 8 characters. You\u2019ll stay signed in on this device.'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              ZField(label: 'Current password', icon: LucideIcons.lock, controller: _cur, obscure: true, error: _curErr),
              const SizedBox(height: 12),
              ZField(label: 'New password', icon: LucideIcons.lock, controller: _new, obscure: true, error: _newErr),
              const SizedBox(height: 12),
              ZField(label: 'Confirm new password', icon: LucideIcons.lock, controller: _conf, obscure: true, error: _confErr),
            ]),
          ),
        ]),
      );
}

class V2ChangeEmail extends StatefulWidget {
  const V2ChangeEmail({super.key});
  @override
  State<V2ChangeEmail> createState() => _V2ChangeEmailState();
}

class _V2ChangeEmailState extends State<V2ChangeEmail> {
  final _new = TextEditingController(), _pw = TextEditingController();
  String? _err, _pwErr;
  bool _busy = false;

  Future<void> _send() async {
    final auth = Supabase.instance.client.auth;
    final email = _new.text.trim();
    if (!RegExp(r"^[\w.+'-]+@[\w-]+(\.[\w-]+)+$").hasMatch(email)) {
      setState(() => _err = 'Enter a valid email address');
      return;
    }
    setState(() {
      _busy = true;
      _err = _pwErr = null;
    });
    try {
      final cur = auth.currentUser?.email ?? '';
      if (cur.isNotEmpty) {
        try {
          await auth.signInWithPassword(email: cur, password: _pw.text);
        } on AuthException {
          setState(() => _pwErr = 'Wrong password');
          return;
        }
      }
      await auth.updateUser(UserAttributes(email: email));
      if (!mounted) return;
      await showZDialog(context,
          icon: LucideIcons.mailCheck,
          tone: ZTone.brand,
          title: 'Check your inbox',
          body: 'We sent a link to $email. Your email changes once you confirm it.',
          actions: (ctx) => [ZButton('Done', onPressed: () => Navigator.pop(ctx))]);
      if (mounted) Navigator.pop(context);
    } on AuthException catch (e) {
      setState(() => _err = e.message);
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = Supabase.instance.client.auth.currentUser?.email ?? '';
    return ZPlainScaffold(
      floating: ZActionBar(child: ZButton('Send verification link', loading: _busy, onPressed: _send)),
      child: ListView(padding: const EdgeInsets.only(bottom: 140), children: [
        const ZTopBar(
            title: 'Change email',
            sub: 'We\u2019ll send a link to your new address. Your email changes once you confirm it.'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            ZField(label: 'Current email', icon: LucideIcons.mail, controller: TextEditingController(text: cur), enabled: false),
            const SizedBox(height: 12),
            ZField(label: 'New email', icon: LucideIcons.mail, controller: _new, keyboard: TextInputType.emailAddress, error: _err),
            const SizedBox(height: 12),
            ZField(label: 'Password', icon: LucideIcons.lock, controller: _pw, obscure: true, error: _pwErr),
          ]),
        ),
      ]),
    );
  }
}
