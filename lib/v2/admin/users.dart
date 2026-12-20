// Admin v2 · Users and Add account: user list with search, filters and sort,
// no-results state, user detail (owner request, role, store access, delete)
// and the three-step add account flow.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/CoustomUserProvider.dart';

import '../kit/kit.dart';
import 'admin_data.dart';
import 'orders.dart';
import 'shell.dart';
import 'stores.dart';

class _UserFilter {
  String role = 'All'; // All / User / Owner / Admin
  bool? access; // null = any
  bool feePaid = false;
  bool requested = false;
  String sort = 'Newest'; // Newest / Last active / Name A-Z
  bool get active => access != null || feePaid || requested || sort != 'Newest';
}

class V2AdminUsers extends StatefulWidget {
  const V2AdminUsers({super.key});
  @override
  State<V2AdminUsers> createState() => _V2AdminUsersState();
}

class _V2AdminUsersState extends State<V2AdminUsers> {
  final _q = TextEditingController();
  final _f = _UserFilter();

  List<CustomUser> _list(AdminData d) {
    final q = _q.text.trim().toLowerCase();
    var l = d.users.where((u) {
      if (_f.role != 'All' && u.role != _f.role) return false;
      if (_f.access != null && u.storeAccess != _f.access) return false;
      if (_f.feePaid && !d.lastPayment.containsKey(u.id)) return false;
      if (_f.requested && !u.ownerRequested) return false;
      if (q.isEmpty) return true;
      return u.name.toLowerCase().contains(q) || u.email.toLowerCase().contains(q) || u.phoneNumber.contains(q);
    }).toList();
    if (_f.sort == 'Name A\u2013Z') l.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (_f.sort == 'Last active') {
      l.sort((a, b) => (d.lastActive[b.id] ?? DateTime(2000)).compareTo(d.lastActive[a.id] ?? DateTime(2000)));
    }
    return l;
  }

  Future<void> _filters(AdminData d) async {
    final f = _UserFilter()
      ..role = _f.role
      ..access = _f.access
      ..feePaid = _f.feePaid
      ..requested = _f.requested
      ..sort = _f.sort;
    final ok = await showZSheet<bool>(context,
        title: 'Filter users',
        builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
              Widget group(String t, List<Widget> chips) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(t.toUpperCase(), style: ZT.overline.copyWith(color: ZC.of(ctx).text3)),
                    ),
                    Wrap(spacing: 8, runSpacing: 8, children: chips),
                  ]);
              final count = (() {
                final saved = (_f.role, _f.access, _f.feePaid, _f.requested);
                _f
                  ..role = f.role
                  ..access = f.access
                  ..feePaid = f.feePaid
                  ..requested = f.requested;
                final n = _list(d).length;
                _f
                  ..role = saved.$1
                  ..access = saved.$2
                  ..feePaid = saved.$3
                  ..requested = saved.$4;
                return n;
              })();
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                group('Role', [
                  for (final r in ['All', 'User', 'Owner', 'Admin'])
                    ZChip(r == 'All' ? 'All' : '${r}s', on: f.role == r, onTap: () => set(() => f.role = r)),
                ]),
                group('Status', [
                  ZChip('Store access on', on: f.access == true, onTap: () => set(() => f.access = f.access == true ? null : true)),
                  ZChip('Store access off', on: f.access == false, onTap: () => set(() => f.access = f.access == false ? null : false)),
                  ZChip('Fee paid', on: f.feePaid, onTap: () => set(() => f.feePaid = !f.feePaid)),
                  ZChip('Owner request', on: f.requested, onTap: () => set(() => f.requested = !f.requested)),
                ]),
                group('Sort by', [
                  for (final s in ['Newest', 'Last active', 'Name A\u2013Z'])
                    ZChip(s, on: f.sort == s, onTap: () => set(() => f.sort = s)),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: ZButton('Reset', kind: ZBtnKind.muted, onPressed: () => set(() {
                          f.role = 'All';
                          f.access = null;
                          f.feePaid = false;
                          f.requested = false;
                          f.sort = 'Newest';
                        })),
                  ),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: ZButton('Show $count results', onPressed: () => Navigator.pop(ctx, true))),
                ]),
              ]);
            }));
    if (ok == true) {
      setState(() {
        _f
          ..role = f.role
          ..access = f.access
          ..feePaid = f.feePaid
          ..requested = f.requested
          ..sort = f.sort;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final c = ZC.of(context);
    final list = _list(d);
    final now = DateTime.now();
    final joinedThisMonth =
        d.users.where((u) => (d.joined[u.id]?.isAfter(DateTime(now.year, now.month)) ?? false)).length;
    int n(String r) => d.users.where((u) => u.role == r).length;
    final req = d.requests;
    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AdminTitle(
            over: 'People',
            title: 'Users',
            sub: '${compactCount(d.users.length)} accounts \u00b7 $joinedThisMonth joined this month'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: GlassSearch(
              hint: 'Search name, email or phone',
              controller: _q,
              onChanged: (_) => setState(() {}),
              onFilter: () => _filters(d)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            ZChip('All ${d.users.length}', on: _f.role == 'All', glass: _f.role != 'All', onTap: () => setState(() => _f.role = 'All')),
            ZChip('Users ${n('User')}', on: _f.role == 'User', glass: _f.role != 'User', onTap: () => setState(() => _f.role = 'User')),
            ZChip('Owners ${n('Owner')}', on: _f.role == 'Owner', glass: _f.role != 'Owner', onTap: () => setState(() => _f.role = 'Owner')),
            ZChip('Admins ${n('Admin')}', on: _f.role == 'Admin', glass: _f.role != 'Admin', onTap: () => setState(() => _f.role = 'Admin')),
          ]),
        ),
      ]),
      body: [
        const SizedBox(height: 8),
        if (req.isNotEmpty && _q.text.isEmpty)
          ZCard(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            padding: const EdgeInsets.all(14),
            onTap: () => setState(() => _f.requested = true),
            child: Row(children: [
              ZIconTile(LucideIcons.userPlus, bg: c.warningSoft, fg: c.warning),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${req.length} owner request${req.length == 1 ? '' : 's'}', style: ZT.labelL.copyWith(color: c.text)),
                  Text('Review who wants to sell on ZING', style: ZT.bodyS.copyWith(color: c.text2)),
                ]),
              ),
              ZBadge('${req.length}', color: c.warning),
              const SizedBox(width: 6),
              Icon(LucideIcons.chevronRight, size: 18, color: c.text3),
            ]),
          ),
        if (list.isEmpty)
          ZEmpty(
            icon: LucideIcons.search,
            title: _q.text.isEmpty ? 'No users here' : 'No users match \u201c${_q.text}\u201d',
            body: 'Check the spelling, or search by email or phone number instead.',
            button: 'Clear search',
            buttonIcon: LucideIcons.x,
            onButton: () => setState(() {
              _q.clear();
              _f
                ..role = 'All'
                ..access = null
                ..feePaid = false
                ..requested = false;
            }),
          )
        else ...[
          ZSection(_f.sort == 'Newest' ? 'Newest first' : _f.sort,
              sub: _f.sort == 'Newest' ? 'Sorted by join date' : null,
              action: 'Sort',
              onAction: () => _filters(d),
              top: 16),
          for (final u in list.take(200)) _UserRow(u),
        ],
      ],
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow(this.u);
  final CustomUser u;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final d = context.read<AdminData>();
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.all(14),
      radius: 22,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminUser(userId: u.id))),
      child: Row(children: [
        ZAvatar(name: u.name.isEmpty ? u.email : u.name, url: u.profileImageUrl, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.name.isEmpty ? 'No name' : u.name, style: ZT.labelL.copyWith(color: c.text)),
            Text('${u.email} \u00b7 joined ${ago(d.joined[u.id])}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          ZPill(u.role, tone: _roleTone(u.role), dot: false),
          if (u.ownerRequested) ...[
            const SizedBox(height: 4),
            const ZPill('Owner request', tone: ZTone.warning),
          ],
        ]),
      ]),
    );
  }
}

ZTone _roleTone(String r) => switch (r) { 'Admin' => ZTone.brand, 'Owner' => ZTone.info, _ => ZTone.neutral };

// ------------------------------------------------------------ user detail

class V2AdminUser extends StatefulWidget {
  const V2AdminUser({super.key, required this.userId});
  final String userId;
  @override
  State<V2AdminUser> createState() => _V2AdminUserState();
}

class _V2AdminUserState extends State<V2AdminUser> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() f, String done, {VoidCallback? undo}) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) zToast(context, done, action: undo == null ? null : 'Undo', onAction: undo);
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRole(AdminData d, CustomUser u) async {
    String pick = u.role;
    final first = u.name.split(' ').first;
    final v = await showZSheet<String>(context,
        title: 'Change role',
        builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
              final c = ZC.of(ctx);
              Widget opt(String r, IconData i, String sub) => ZCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    radius: 20,
                    color: pick == r ? c.primarySoft : c.surface2,
                    border: pick == r ? ZC.primary : null,
                    onTap: () => set(() => pick = r),
                    child: Row(children: [
                      Icon(i, size: 20, color: pick == r ? c.textBrand : c.text2),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r == 'Owner' ? 'Store owner' : r, style: ZT.labelL.copyWith(color: c.text)),
                          Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
                        ]),
                      ),
                      Icon(pick == r ? LucideIcons.circleCheck : LucideIcons.circle,
                          size: 22, color: pick == r ? ZC.primary : c.text3),
                    ]),
                  );
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('$first can use ZING as this role. You can change it again later.',
                    style: ZT.bodyM.copyWith(color: c.text2)),
                const SizedBox(height: 14),
                opt('User', LucideIcons.user, 'Shops, orders and chats with stores'),
                opt('Owner', LucideIcons.store, 'Runs a store; needs the registration fee'),
                opt('Admin', LucideIcons.shieldCheck, 'Full access to this admin space'),
                const SizedBox(height: 8),
                ZButton(pick == u.role ? 'Keep role' : 'Make $first ${pick == 'Admin' ? 'an admin' : pick == 'Owner' ? 'a store owner' : 'a user'}',
                    onPressed: () => Navigator.pop(ctx, pick)),
              ]);
            }));
    if (v == null || v == u.role) return;
    final old = u.role;
    await _run(() => d.setRole(u, v), '$first is now ${v == 'Admin' ? 'an admin' : v == 'Owner' ? 'a store owner' : 'a user'}',
        undo: () => d.setRole(u, old));
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final u = d.user(widget.userId);
    if (u == null) {
      return const ZPlainScaffold(child: Column(children: [ZTopBar(), Expanded(child: Center(child: Text('Account not found')))]));
    }
    final c = ZC.of(context);
    final me = context.read<CustomUserProvider>().user;
    final store = d.storeOf(u.id);
    final pay = d.lastPayment[u.id];
    final orders = d.ordersOf(u.id);
    final first = u.name.split(' ').first;
    final request = u.ownerRequested && u.role == 'User';

    Widget stat(String v, String k) => Expanded(
          child: Column(children: [
            Text(v, style: ZT.titleS.copyWith(color: ZC.heroText)),
            Text(k, style: ZT.caption.copyWith(color: c.heroTextMuted)),
          ]),
        );

    return ZHeroScaffold(
      onRefresh: d.load,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Row(children: [
            ZCircle(LucideIcons.chevronLeft, glass: true, onTap: () => Navigator.pop(context)),
            const Spacer(),
            if (u.id != me?.id)
              ZCircle(LucideIcons.ellipsisVertical, glass: true, onTap: () => showZSheet(context,
                  builder: (ctx) => ZGroup([
                        ZRow(LucideIcons.userCog, 'Change role', onTap: () {
                          Navigator.pop(ctx);
                          _changeRole(d, u);
                        }),
                        ZRow(LucideIcons.trash2, 'Delete account', danger: true, onTap: () {
                          Navigator.pop(ctx);
                          _delete(d, u);
                        }),
                      ], margin: EdgeInsets.zero))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Row(children: [
            ZAvatar(name: u.name.isEmpty ? u.email : u.name, url: u.profileImageUrl, size: 60, ring: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(u.name.isEmpty ? 'No name' : u.name, style: ZT.titleL.copyWith(color: ZC.heroText)),
                Text([u.email, u.phoneNumber].where((x) => x.isNotEmpty).join(' \u00b7 '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
                const SizedBox(height: 6),
                Row(children: [
                  ZPill(u.role, tone: _roleTone(u.role), dot: false, solidBg: true),
                  if (u.ownerRequested) ...[
                    const SizedBox(width: 6),
                    const ZPill('Owner request', tone: ZTone.warning, solidBg: true),
                  ],
                ]),
              ]),
            ),
          ]),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
          ),
          child: Row(children: [
            stat(monthYear(d.joined[u.id]), request ? 'Asked' : 'Joined'),
            stat('${orders.length}', 'Orders'),
            stat(ago(d.lastActive[u.id]), 'Last active'),
          ]),
        ),
      ]),
      floating: request
          ? ZActionBar(
              child: Row(children: [
                Expanded(
                  child: ZButton('Decline', kind: ZBtnKind.dangerSoft, onPressed: _busy
                      ? null
                      : () => _run(() => d.reviewRequest(u, false), 'Request declined')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ZButton('Approve', icon: LucideIcons.check, loading: _busy, onPressed: _busy
                      ? null
                      : () => _run(() => d.reviewRequest(u, true), '$first is now a store owner')),
                ),
              ]),
            )
          : null,
      body: [
        const SizedBox(height: 12),
        if (request)
          ZCard(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                ZIconTile(LucideIcons.userPlus, bg: c.warningSoft, fg: c.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Wants to sell on ZING', style: ZT.labelL.copyWith(color: c.text)),
                    Text('Sent from the sign-up screen', style: ZT.bodyS.copyWith(color: c.text2)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                  'If you approve, $first becomes a store owner. The store stays hidden until the ${rs(d.fee)} registration fee is paid.',
                  style: ZT.bodyS.copyWith(color: c.text2)),
            ]),
          ),
        const ZSection('Account', top: 12),
        ZGroup([
          ZRow(LucideIcons.userCog, 'Role', value: u.role, onTap: u.id == me?.id ? null : () => _changeRole(d, u)),
          if (u.isOwner)
            ZRow(LucideIcons.store, 'Store access',
                sub: u.storeAccess ? 'Store is visible to shoppers' : 'Owner can\u2019t sell; store hidden',
                toggle: u.storeAccess,
                onToggle: _busy
                    ? null
                    : (v) => _confirmAccess(d, u, v)),
          ZRow(LucideIcons.banknote, 'Registration fee',
              sub: pay == null ? 'Not paid yet' : 'Paid ${rs(pay.amount)} \u00b7 ${dayMonthYear(pay.paymentDate.toDate())}',
              chevron: false),
          if (u.isOwner) ZRow(LucideIcons.calendarClock, 'Access until', value: dayMonthYear(d.accessUntil(u.id)), chevron: false),
        ]),
        if (store != null) ...[
          ZSection('Store',
              action: 'Open',
              onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminStore(storeId: store.id!)))),
          ZGroup([
            ZRow(LucideIcons.store, store.name,
                sub: '${store.category} \u00b7 ${d.storeState(store)}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2AdminStore(storeId: store.id!)))),
          ]),
        ],
        ZSection('Orders', action: orders.isEmpty ? null : 'See all', onAction: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => V2AdminOrdersByUser(userId: u.id)))),
        if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('No orders yet.', style: ZT.bodyM.copyWith(color: c.text2)),
          )
        else
          for (final o in orders.take(3)) AdminOrderRow(o),
        if (u.id != me?.id) ...[
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ZButton('Delete account', kind: ZBtnKind.dangerSoft, icon: LucideIcons.trash2, onPressed: () => _delete(d, u)),
          ),
        ],
        if (request) const SizedBox(height: 60),
      ],
    );
  }

  Future<void> _confirmAccess(AdminData d, CustomUser u, bool on) async {
    final first = u.name.split(' ').first;
    final ok = await zConfirm(context,
        icon: on ? LucideIcons.store : LucideIcons.eyeOff,
        tone: on ? ZTone.success : ZTone.warning,
        danger: !on,
        title: on ? 'Give $first store access?' : 'Turn off store access?',
        body: on
            ? 'This records a ${rs(d.fee)} payment for 30 days and shows their store to shoppers. Only do this once the fee is paid.'
            : 'Their store is hidden from shoppers and they can\u2019t sell until access is turned on again.',
        confirm: on ? 'Give access' : 'Turn off');
    if (!ok) return;
    await _run(() => d.setAccess(u, on), on ? 'Store access on' : 'Store access off');
  }

  Future<void> _delete(AdminData d, CustomUser u) async {
    final first = u.name.split(' ').first;
    final store = d.storeOf(u.id);
    final ok = await zConfirm(context,
        title: 'Delete $first\u2019s account?',
        body: 'They won\u2019t be able to sign in.${store != null ? ' ${store.name} will be removed.' : ''} This cannot be undone.',
        confirm: 'Delete account');
    if (!ok || !mounted) return;
    try {
      await d.deleteUser(u);
      if (!mounted) return;
      Navigator.pop(context);
      zToast(context, 'Account deleted');
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    }
  }
}

// ------------------------------------------------------------ add account

class V2AddAccount extends StatefulWidget {
  const V2AddAccount({super.key});
  @override
  State<V2AddAccount> createState() => _V2AddAccountState();
}

class _V2AddAccountState extends State<V2AddAccount> {
  int _step = 0;
  String _role = 'Owner';
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  bool _tried = false, _busy = false, _done = false;
  String? _emailTaken;

  String? get _nameErr => _tried && _name.text.trim().isEmpty ? 'Enter their full name' : null;
  String? get _emailErr {
    if (_emailTaken != null) return _emailTaken;
    if (!_tried) return null;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim()) ? null : 'Enter a valid email';
  }

  String? get _passErr => _tried && _pass.text.length < 8 ? 'At least 8 characters' : null;

  String get _roleLabel => _role == 'Owner' ? 'Store owner' : _role;

  void _next() {
    if (_step == 1) {
      setState(() => _tried = true);
      final taken = context.read<AdminData>().users.any((u) => u.email.toLowerCase() == _email.text.trim().toLowerCase());
      _emailTaken = taken ? 'This email already has a ZING account' : null;
      if (_nameErr != null || _emailErr != null || _passErr != null) return setState(() {});
    }
    setState(() => _step++);
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      await AdminData.i.addUser(
          name: _name.text.trim(), email: _email.text.trim(), phone: _phone.text.trim(), password: _pass.text, role: _role);
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final first = _name.text.trim().split(' ').first;
    if (_done) {
      return ZHeroScaffold(
        overlap: 0,
        hero: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
          child: Column(children: [
            Align(
                alignment: Alignment.centerLeft,
                child: ZCircle(LucideIcons.x, glass: true, onTap: () => Navigator.pop(context))),
            const SizedBox(height: 40),
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.1)),
              alignment: Alignment.center,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.success),
                child: const Icon(LucideIcons.check, size: 38, color: Colors.white),
              ),
            ),
            const SizedBox(height: 24),
            Text('Account created', style: ZT.displayL.copyWith(color: ZC.heroText)),
            const SizedBox(height: 8),
            Text('${_name.text.trim()} can now sign in as ${_role == 'Admin' ? 'an admin' : _role == 'Owner' ? 'a store owner' : 'a user'}.',
                textAlign: TextAlign.center, style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
          ]),
        ),
        body: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Column(children: [
              ZButton('View account', arrow: true, onPressed: () {
                final u = AdminData.i.users.where((u) => u.email.toLowerCase() == _email.text.trim().toLowerCase()).firstOrNull;
                if (u == null) return Navigator.pop(context);
                Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => V2AdminUser(userId: u.id)));
              }),
              const SizedBox(height: 10),
              ZButton('Add another account', kind: ZBtnKind.muted, icon: LucideIcons.userPlus, onPressed: () {
                setState(() {
                  _done = false;
                  _step = 0;
                  _tried = false;
                  _name.clear();
                  _email.clear();
                  _phone.clear();
                  _pass.clear();
                });
              }),
              const SizedBox(height: 10),
              ZButton('Back to overview', kind: ZBtnKind.outline, onPressed: () {
                AdminTab.i.go(0);
                Navigator.pop(context);
              }),
            ]),
          ),
        ],
      );
    }

    const titles = ['Who are you adding?', 'Their details', 'Check and create'];
    final subs = [
      'Pick a role. You can change it later from their profile.',
      '$_roleLabel \u00b7 ${first.isEmpty ? 'They' : first} will sign in with this email.',
      'Nothing is saved until you tap Create account.',
    ];
    Widget roleOpt(String r, IconData i, String sub) => ZCard(
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          padding: const EdgeInsets.all(16),
          radius: 22,
          color: _role == r ? c.primarySoft : c.surface,
          border: _role == r ? ZC.primary : null,
          onTap: () => setState(() => _role = r),
          child: Row(children: [
            ZIconTile(i, bg: _role == r ? Colors.white : c.surface2, fg: _role == r ? c.textBrand : c.text2),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r == 'Owner' ? 'Store owner' : r, style: ZT.labelL.copyWith(color: c.text)),
                Text(sub, style: ZT.bodyS.copyWith(color: c.text2)),
              ]),
            ),
            Icon(_role == r ? LucideIcons.circleCheck : LucideIcons.circle, color: _role == r ? ZC.primary : c.text3),
          ]),
        );
    return ZHeroScaffold(
      hero: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ZCircle(LucideIcons.x, glass: true, onTap: () => Navigator.pop(context)),
          const SizedBox(height: 24),
          Text('STEP ${_step + 1} OF 3', style: ZT.overline.copyWith(color: c.heroTextMuted)),
          const SizedBox(height: 6),
          Text(titles[_step], style: ZT.displayL.copyWith(color: ZC.heroText, fontSize: 30)),
          const SizedBox(height: 6),
          Text(subs[_step], style: ZT.bodyM.copyWith(color: c.heroTextMuted)),
          const SizedBox(height: 16),
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                        color: i <= _step ? Colors.white : Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 6),
                  Text(['Role', 'Details', 'Review'][i], style: ZT.caption.copyWith(color: c.heroTextMuted)),
                ]),
              ),
            ],
          ]),
        ]),
      ),
      floating: ZActionBar(
        child: _step == 0
            ? ZButton('Continue', arrow: true, onPressed: _next)
            : Row(children: [
                Expanded(child: ZButton('Back', kind: ZBtnKind.muted, onPressed: () => setState(() => _step--))),
                const SizedBox(width: 10),
                Expanded(
                  child: _step == 1
                      ? ZButton('Continue', onPressed: _next)
                      : ZButton('Create account', icon: LucideIcons.userPlus, loading: _busy, onPressed: _busy ? null : _create),
                ),
              ]),
      ),
      body: [
        const SizedBox(height: 16),
        if (_step == 0) ...[
          roleOpt('User', LucideIcons.user, 'Can shop, order and chat with stores'),
          roleOpt('Owner', LucideIcons.store, 'Runs a store once the registration fee is paid'),
          roleOpt('Admin', LucideIcons.shieldCheck, 'Full access to this admin space'),
        ] else if (_step == 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              ZField(label: 'Full name', icon: LucideIcons.user, controller: _name, error: _nameErr),
              const SizedBox(height: 12),
              ZField(
                  label: 'Email',
                  icon: LucideIcons.mail,
                  controller: _email,
                  keyboard: TextInputType.emailAddress,
                  error: _emailErr,
                  onChanged: (_) => setState(() => _emailTaken = null)),
              const SizedBox(height: 12),
              ZField(label: 'Phone', icon: LucideIcons.phone, controller: _phone, keyboard: TextInputType.phone),
              const SizedBox(height: 12),
              ZField(
                  label: 'Temporary password',
                  icon: LucideIcons.keyRound,
                  controller: _pass,
                  obscure: true,
                  error: _passErr,
                  help: 'Share it with them. They can change it after signing in.'),
            ]),
          )
        else ...[
          ZCard(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              Row(children: [
                ZIconTile(_role == 'Owner' ? LucideIcons.store : (_role == 'Admin' ? LucideIcons.shieldCheck : LucideIcons.user)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_name.text.trim(), style: ZT.labelL.copyWith(color: c.text)),
                    Text(_roleLabel, style: ZT.bodyS.copyWith(color: c.text2)),
                  ]),
                ),
                ZLink('Edit', onTap: () => setState(() => _step = 0)),
              ]),
              const SizedBox(height: 12),
              ZDivider(),
              const SizedBox(height: 8),
              ZKV('Email', _email.text.trim()),
              ZKV('Phone', _phone.text.trim().isEmpty ? '\u2014' : _phone.text.trim()),
              const ZKV('Password', 'Temporary'),
              if (_role == 'Owner') ZKV('Registration fee', '${rs(AdminData.i.fee)} \u00b7 not paid'),
            ]),
          ),
          if (_role == 'Owner')
            Container(
              margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                Icon(LucideIcons.info, size: 16, color: c.info),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Their store stays hidden from shoppers until the registration fee is paid.',
                      style: ZT.bodyS.copyWith(color: c.info)),
                ),
              ]),
            ),
        ],
      ],
    );
  }
}
