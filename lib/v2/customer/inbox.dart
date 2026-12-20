// Customer v2 · Favourites, Inbox & Help: favourite shops, notifications,
// messages list, chat (shared with the store owner side), help & support
// and payment history.
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zing/Modal/ChatMessage.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Modal/NotificationModel.dart';
import 'package:zing/Service/ApiClient.dart';
import 'package:zing/Service/ChatProvider.dart';
import 'package:zing/Service/CoustomUserProvider.dart';
import 'package:zing/Service/NotificationProvider.dart';
import 'package:zing/Service/StoreProvider.dart';
import 'package:zing/config/business_config.dart';

import '../kit/kit.dart';
import 'common.dart';
import 'store.dart';

// ---------------------------------------------------------------- favourites

class V2Favourites extends StatelessWidget {
  const V2Favourites({super.key});
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final user = context.watch<CustomUserProvider>().user;
    final ids = user?.favorites ?? const <String>[];
    final stores = context.watch<StoreProvider>().stores.where((s) => ids.contains(s.id)).toList();
    return ZPlainScaffold(
      child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
        ZTopBar(
            title: 'Favourites',
            sub: stores.isEmpty ? null : '${stores.length} shops you love. Tap the heart to remove one.'),
        if (stores.isEmpty)
          ZEmpty(
            icon: LucideIcons.heart,
            title: 'No favourite shops yet',
            body: 'Tap the heart on any shop to save it here.',
            button: 'Find shops',
            buttonIcon: LucideIcons.compass,
            onButton: () {
              BagTabRequest.i.open(1);
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
          )
        else
          for (final s in stores)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: StoreRow(
                store: s,
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2Store(store: s))),
              ),
            ),
        if (stores.isNotEmpty) SizedBox(height: 8, child: ColoredBox(color: c.canvas)),
      ]),
    );
  }
}

// ------------------------------------------------------------- notifications

class V2Notifications extends StatelessWidget {
  const V2Notifications({super.key});

  static (IconData, ZTone) look(ZingNotification n) {
    final t = '${n.type} ${n.title}'.toLowerCase();
    if (t.contains('cancel')) return (LucideIcons.circleX, ZTone.error);
    if (t.contains('deliver')) return (LucideIcons.packageCheck, ZTone.success);
    if (t.contains('accept') || t.contains('ready')) return (LucideIcons.circleCheck, ZTone.success);
    if (t.contains('message') || t.contains('chat')) return (LucideIcons.messageCircle, ZTone.info);
    if (t.contains('ship') || t.contains('out for')) return (LucideIcons.truck, ZTone.brand);
    if (n.type == 'promo') return (LucideIcons.tag, ZTone.warning);
    if (n.type == 'order') return (LucideIcons.shoppingBag, ZTone.brand);
    return (LucideIcons.bell, ZTone.brand);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<NotificationProvider>();
    final c = ZC.of(context);
    final today = p.todayNotifications;
    final earlier = p.notifications.where((n) => !today.contains(n)).toList();
    return ZPlainScaffold(
      child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
        ZTopBar(
          title: 'Notifications',
          actions: [
            if (p.unreadCount > 0)
              ZChip('Read all', on: false, onTap: () => p.markAllAsRead()),
          ],
        ),
        if (p.isLoading)
          for (var i = 0; i < 4; i++)
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 10), child: ZSkeleton(height: 84, radius: 24))
        else if (p.notifications.isEmpty)
          const ZEmpty(
            icon: LucideIcons.bellRing,
            title: 'You\u2019re all caught up',
            body: 'Order updates and messages from shops will show up here.',
          )
        else ...[
          if (today.isNotEmpty) ...[
            const ZOverline('Today', padding: EdgeInsets.fromLTRB(20, 4, 20, 10)),
            for (final n in today) _NoteCard(n),
          ],
          if (earlier.isNotEmpty) ...[
            const ZOverline('Earlier', padding: EdgeInsets.fromLTRB(20, 14, 20, 10)),
            for (final n in earlier) _NoteCard(n),
          ],
          const SizedBox(height: 8),
          Center(
            child: ZLink('Clear all', color: c.error, onTap: () async {
              final ok = await zConfirm(context,
                  title: 'Clear all notifications?',
                  body: 'This removes every notification from your list.',
                  confirm: 'Clear all');
              if (!ok) return;
              final uid = Supabase.instance.client.auth.currentUser?.id;
              if (uid == null) return;
              try {
                await Supabase.instance.client.from('notifications').delete().eq('user_id', uid);
              } catch (e) {
                if (context.mounted) zToast(context, friendlyError(e), error: true);
              }
            }),
          ),
        ],
      ]),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard(this.n);
  final ZingNotification n;
  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final (icon, tone) = V2Notifications.look(n);
    final (fg, bg) = ZPill.colors(context, tone);
    final d = n.createdAt.toDate();
    final today = DateUtils.isSameDay(d, DateTime.now());
    return ZCard(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.all(14),
      radius: 24,
      border: n.isRead ? c.borderSubtle : null,
      color: n.isRead ? c.canvas : c.surface,
      onTap: () => context.read<NotificationProvider>().markAsRead(n.id),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ZIconTile(icon, bg: bg, fg: fg, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(n.title,
                      style: ZT.labelL.copyWith(color: c.text), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text(today ? shortDate(d).split(', ').last : shortDate(d, time: false),
                  style: ZT.caption.copyWith(color: c.text3)),
              if (!n.isRead) ...[
                const SizedBox(width: 4),
                Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: ZC.secondary, shape: BoxShape.circle)),
              ],
            ]),
            const SizedBox(height: 3),
            Text(n.body, style: ZT.bodyS.copyWith(color: c.text2), maxLines: 3, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ messages

class _ChatSummary {
  _ChatSummary(this.id, this.storeId, this.last, this.at);
  final String id, storeId, last;
  final DateTime at;
}

class V2Messages extends StatefulWidget {
  const V2Messages({super.key});
  @override
  State<V2Messages> createState() => _V2MessagesState();
}

class _V2MessagesState extends State<V2Messages> {
  List<_ChatSummary>? _chats;
  Object? _error;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = Supabase.instance.client;
    final uid = db.auth.currentUser?.id;
    if (uid == null) return setState(() => _chats = []);
    try {
      final rows = await db
          .from('chats')
          .select('id, store_id, last_message, last_updated')
          .eq('user_id', uid)
          .order('last_updated', ascending: false);
      final list = (rows as List)
          .map((r) => _ChatSummary(r['id'], r['store_id'], r['last_message'] ?? '',
              DateTime.tryParse(r['last_updated'] ?? '')?.toLocal() ?? DateTime.now()))
          .toList();
      if (!mounted) return;
      final sp = context.read<StoreProvider>();
      for (final ch in list) {
        if (!sp.stores.any((s) => s.id == ch.storeId)) await sp.fetchStore(ch.storeId);
      }
      if (mounted) setState(() => _chats = list);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final stores = context.watch<StoreProvider>().stores;
    Store? storeOf(String id) => stores.where((s) => s.id == id).firstOrNull;
    final chats = (_chats ?? [])
        .where((ch) => _q.isEmpty || (storeOf(ch.storeId)?.name ?? '').toLowerCase().contains(_q.toLowerCase()))
        .toList();
    final uid = Supabase.instance.client.auth.currentUser?.id ?? '';
    return ZPlainScaffold(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
          const ZTopBar(title: 'Messages'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: ZSearchBar(hint: 'Search messages', onChanged: (v) => setState(() => _q = v)),
          ),
          if (_error != null)
            ZErrorState(body: friendlyError(_error!), onRetry: () {
              setState(() => _error = null);
              _load();
            })
          else if (_chats == null)
            for (var i = 0; i < 4; i++)
              const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 10), child: ZSkeleton(height: 72, radius: 24))
          else if (chats.isEmpty)
            const ZEmpty(
                icon: LucideIcons.messageCircle,
                title: 'No messages yet',
                body: 'Ask a shop about a product from its page and the chat shows up here.')
          else
            for (final ch in chats)
              Builder(builder: (_) {
                final s = storeOf(ch.storeId);
                final name = s?.name ?? 'Shop';
                return ZCard(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  padding: const EdgeInsets.all(12),
                  radius: 24,
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => V2Chat(
                            chatId: ch.id, storeId: ch.storeId, title: name, photo: s?.imageUrl ?? '', customerId: uid)));
                    _load();
                  },
                  child: Row(children: [
                    ZAvatar(name: name, url: s?.imageUrl, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: ZT.labelL.copyWith(color: c.text)),
                        const SizedBox(height: 3),
                        Text(ch.last.startsWith('${ch.id}/') ? 'Photo' : ch.last,
                            style: ZT.bodyS.copyWith(color: c.text2), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text(DateUtils.isSameDay(ch.at, DateTime.now()) ? shortDate(ch.at).split(', ').last : shortDate(ch.at, time: false),
                        style: ZT.caption.copyWith(color: c.text3)),
                  ]),
                );
              }),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------- chat

/// One chat between a customer and a shop. The customer opens it from a shop
/// or an order (the chat is created if needed); the store owner opens it from
/// their chat list with [chatId] and [asOwner].
class V2Chat extends StatefulWidget {
  const V2Chat({
    super.key,
    required this.storeId,
    required this.title,
    required this.photo,
    required this.customerId,
    this.chatId,
    this.asOwner = false,
  });
  final String storeId, title, photo, customerId;
  final String? chatId;
  final bool asOwner;
  @override
  State<V2Chat> createState() => _V2ChatState();
}

class _V2ChatState extends State<V2Chat> {
  final _text = TextEditingController();
  late final ChatProvider _chat = ChatProvider();
  String? _chatId;
  Object? _error;
  DateTime? _lastSeen;
  Message? _reply;
  String? _lang; // null = original
  final Map<String, String> _translated = {};

  String get _me => Supabase.instance.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final id = widget.chatId ??
          await _chat.createChat(userId: widget.customerId, storeId: widget.storeId);
      await _chat.fetchMessages(id);
      final seen = await _chat.partnerLastSeen(id);
      if (mounted) setState(() {
        _chatId = id;
        _lastSeen = seen;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    _chat.dispose();
    _text.dispose();
    super.dispose();
  }

  String _who(Message m) => m.senderId == _me ? 'You' : widget.title;

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _chatId == null) return;
    final r = _reply;
    _text.clear();
    setState(() => _reply = null);
    try {
      await _chat.sendMessage(_chatId!, _me, t,
          replyToText: r == null ? null : (r.isImage ? 'Photo' : r.message),
          replyToSenderName: r == null ? null : _who(r));
    } catch (e) {
      if (mounted) zToast(context, 'Message not sent. Check your connection.', error: true);
    }
  }

  Future<void> _attach() async {
    if (_chatId == null) return;
    final src = await showZSheet<ImageSource>(context,
        title: 'Send a photo',
        builder: (ctx) => ZGroup([
              ZRow(LucideIcons.camera, 'Take photo', onTap: () => Navigator.pop(ctx, ImageSource.camera)),
              ZRow(LucideIcons.image, 'Choose from library', onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
            ], margin: EdgeInsets.zero));
    if (src == null) return;
    final x = await ImagePicker().pickImage(source: src, imageQuality: 80, maxWidth: 1600);
    if (x == null) return;
    try {
      await _chat.sendImage(_chatId!, _me, File(x.path));
    } catch (_) {
      if (mounted) zToast(context, 'Photo not sent. Try again.', error: true);
    }
  }

  void _translate(Message m) {
    final lang = _lang;
    if (lang == null || m.isImage) return;
    final key = '${m.messageId}_$lang';
    if (_translated.containsKey(key)) return;
    _translated[key] = m.message;
    ApiClient.post('/translate', {'text': m.message, 'target': lang}).then((d) {
      _translated[key] = (d['text'] as String?) ?? m.message;
      if (mounted) setState(() {});
    }).catchError((_) {});
  }

  String _presence() {
    final s = _lastSeen;
    if (s == null) return widget.asOwner ? 'Customer' : 'Shop on ZING';
    final m = DateTime.now().difference(s).inMinutes;
    if (m < 3) return 'Online now';
    if (m < 60) return 'Active $m min ago';
    return 'Last seen ${shortDate(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    return ChangeNotifierProvider.value(
      value: _chat,
      child: ZPlainScaffold(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Row(children: [
              ZCircle(LucideIcons.chevronLeft, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()),
              const SizedBox(width: 10),
              ZAvatar(name: widget.title, url: widget.photo, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.title, style: ZT.labelL.copyWith(color: c.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(_presence(),
                      style: ZT.caption.copyWith(color: _presence() == 'Online now' ? c.success : c.text3)),
                ]),
              ),
              ZChip(_lang == null ? 'EN' : _lang!.toUpperCase(),
                  icon: LucideIcons.languages, on: _lang != null, onTap: _pickLang),
            ]),
          ),
          Expanded(child: _body(c)),
          _composer(c),
        ]),
      ),
    );
  }

  Future<void> _pickLang() async {
    const langs = {'Original': null, 'English': 'en', 'Sinhala': 'si', 'Tamil': 'ta'};
    final v = await showZSheet<String>(context,
        title: 'Translate messages',
        builder: (ctx) => ZGroup([
              for (final e in langs.entries)
                ZRow(LucideIcons.languages, e.key,
                    chevron: false,
                    trailing: (_lang == e.value) ? Icon(LucideIcons.check, color: ZC.of(ctx).textBrand) : null,
                    onTap: () => Navigator.pop(ctx, e.value ?? '-')),
            ], margin: EdgeInsets.zero));
    if (v == null) return;
    setState(() => _lang = v == '-' ? null : v);
  }

  Widget _body(ZC c) {
    if (_error != null) {
      return ZErrorState(body: friendlyError(_error!), onRetry: () {
        setState(() => _error = null);
        _open();
      });
    }
    if (_chatId == null) return const Center(child: CircularProgressIndicator());
    return Consumer<ChatProvider>(builder: (context, p, _) {
      final msgs = p.messages;
      if (msgs.isEmpty) {
        return ZEmpty(
            icon: LucideIcons.messageCircle,
            title: 'Say hello',
            body: widget.asOwner ? 'Reply to your customer here.' : 'Ask ${widget.title} anything about a product.');
      }
      return ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        itemCount: msgs.length,
        itemBuilder: (_, i) {
          final m = msgs[i];
          final older = i + 1 < msgs.length ? msgs[i + 1] : null;
          final dayBreak = older == null || !DateUtils.isSameDay(older.timestamp, m.timestamp);
          _translate(m);
          return Column(children: [
            if (dayBreak)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(shortDate(m.timestamp, time: false), style: ZT.caption.copyWith(color: c.text3)),
              ),
            _Bubble(
              m: m,
              mine: m.senderId == _me,
              text: _lang == null ? m.message : (_translated['${m.messageId}_$_lang'] ?? m.message),
              chat: p,
              onReply: () => setState(() => _reply = m),
              onDelete: m.senderId == _me
                  ? () async {
                      final ok = await zConfirm(context,
                          title: 'Delete message?', body: 'It is removed for both of you.', confirm: 'Delete');
                      if (ok) p.deleteMessage(_chatId!, m);
                    }
                  : null,
            ),
          ]);
        },
      );
    });
  }

  Widget _composer(ZC c) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(30), boxShadow: ZShadow.float(context)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_reply != null)
            Container(
              margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Replying to ${_who(_reply!)}', style: ZT.labelS.copyWith(color: c.textBrand)),
                    Text(_reply!.isImage ? 'Photo' : _reply!.message,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
                  ]),
                ),
                ZCircle(LucideIcons.x, size: 32, iconSize: 16, onTap: () => setState(() => _reply = null)),
              ]),
            ),
          Row(children: [
            ZCircle(LucideIcons.paperclip, size: 40, bg: c.surface2, tooltip: 'Attach photo', onTap: _attach),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(22)),
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  style: ZT.bodyM.copyWith(color: c.text),
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Message ${widget.title}',
                    hintStyle: ZT.bodyM.copyWith(color: c.text3),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ZCircle(LucideIcons.send, size: 40, bg: ZC.primary, color: Colors.white, tooltip: 'Send', onTap: _send),
          ]),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m, required this.mine, required this.text, required this.chat, this.onReply, this.onDelete});
  final Message m;
  final bool mine;
  final String text;
  final ChatProvider chat;
  final VoidCallback? onReply, onDelete;

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final fg = mine ? Colors.white : c.text;
    final time = '${m.timestamp.hour.toString().padLeft(2, '0')}:${m.timestamp.minute.toString().padLeft(2, '0')}';
    Widget content;
    if (m.isImage) {
      content = FutureBuilder<String>(
        future: chat.imageUrlFor(m.message),
        builder: (_, s) {
          final url = s.data;
          final img = url == null
              ? const ZSkeleton(width: 220, height: 220, radius: 18)
              : url.startsWith('/')
                  ? Image.file(File(url), width: 220, height: 220, fit: BoxFit.cover)
                  : CachedNetworkImage(imageUrl: url, width: 220, height: 220, fit: BoxFit.cover);
          return GestureDetector(
            onTap: url == null || url.startsWith('/')
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => V2ImageViewer(url: url))),
            child: Stack(children: [
              ClipRRect(borderRadius: BorderRadius.circular(18), child: img),
              if (m.isUploading)
                const Positioned.fill(child: Center(child: CircularProgressIndicator(color: Colors.white))),
            ]),
          );
        },
      );
    } else {
      content = Text(text, style: ZT.bodyM.copyWith(color: fg));
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => showZSheet(context,
            builder: (ctx) => ZGroup([
                  ZRow(LucideIcons.reply, 'Reply', onTap: () {
                    Navigator.pop(ctx);
                    onReply?.call();
                  }),
                  if (onDelete != null)
                    ZRow(LucideIcons.trash2, 'Delete', danger: true, onTap: () {
                      Navigator.pop(ctx);
                      onDelete!();
                    }),
                ], margin: EdgeInsets.zero)),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.74),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: m.isImage ? const EdgeInsets.all(6) : const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: mine ? ZC.primary : c.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(22),
              topRight: const Radius.circular(22),
              bottomLeft: Radius.circular(mine ? 22 : 6),
              bottomRight: Radius.circular(mine ? 6 : 22),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (m.replyToText != null)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                decoration: BoxDecoration(
                  color: mine ? Colors.white.withValues(alpha: 0.16) : c.surface2,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.replyToSenderName ?? '',
                      style: ZT.labelS.copyWith(color: mine ? Colors.white : c.textBrand)),
                  Text(m.replyToText!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZT.bodyS.copyWith(color: mine ? Colors.white70 : c.text2)),
                ]),
              ),
            content,
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(time, style: ZT.micro.copyWith(color: mine ? Colors.white70 : c.text3)),
              if (mine) ...[
                const SizedBox(width: 4),
                Icon(m.isUploading || m.isSending ? LucideIcons.clock : LucideIcons.checkCheck,
                    size: 13, color: Colors.white70),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

class V2ImageViewer extends StatelessWidget {
  const V2ImageViewer({super.key, required this.url});
  final String url;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: Stack(children: [
          Positioned.fill(
              child: InteractiveViewer(child: Center(child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain)))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ZCircle(LucideIcons.x, glass: true, tooltip: 'Close', onTap: () => Navigator.pop(context)),
            ),
          ),
        ]),
      );
}

// ---------------------------------------------------------------------- help

class V2Help extends StatefulWidget {
  const V2Help({super.key});
  @override
  State<V2Help> createState() => _V2HelpState();
}

class _V2HelpState extends State<V2Help> {
  int _open = 0;
  static const _faq = [
    ('How do I track my order?',
        'Open Orders, pick the order and you\u2019ll see each step from Pending to Delivered.'),
    ('Can I cancel an order?',
        'Yes, while the order is still Pending. Open the order and tap Cancel order. Once the shop has processed it, message the shop.'),
    ('How do delivery fees work?',
        'Each shop sets its own delivery options. You\u2019ll see pickup or delivery at checkout before you place the order.'),
    ('How do I contact a shop?',
        'Open the shop or one of your orders and tap Message. Your chats are kept under Profile, Messages.'),
    ('How do I pay?',
        'You pay the shop directly, in cash on delivery or when you pick up your order.'),
  ];

  Future<void> _go(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final digits = BusinessConfig.supportWhatsAppDisplay.replaceAll(RegExp(r'[^0-9]'), '');
    Widget card(IconData i, Color bg, String t, String s, VoidCallback onTap) => Expanded(
          child: ZCard(
            padding: const EdgeInsets.all(12),
            radius: 22,
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ZIconTile(i, bg: bg, fg: Colors.white, size: 40),
              const SizedBox(height: 14),
              Text(t, style: ZT.labelL.copyWith(color: c.text)),
              Text(s, style: ZT.caption.copyWith(color: c.text3), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        );
    return ZPlainScaffold(
      child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
        const ZTopBar(
            over: 'Help & support',
            title: 'How can we help?',
            sub: 'Our team replies every day from 8 AM to 8 PM.'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            card(LucideIcons.phone, ZC.primary, 'Call us', BusinessConfig.supportPhoneDisplay,
                () => _go('tel:${BusinessConfig.supportPhoneDisplay.replaceAll(' ', '')}')),
            const SizedBox(width: 10),
            card(LucideIcons.mail, ZC.accent, 'Email', BusinessConfig.supportEmail,
                () => _go('mailto:${BusinessConfig.supportEmail}')),
            const SizedBox(width: 10),
            card(LucideIcons.messageCircle, c.success, 'WhatsApp', 'Chat now', () => _go('https://wa.me/$digits')),
          ]),
        ),
        const ZSection('Common questions', top: 24),
        for (var i = 0; i < _faq.length; i++)
          ZCard(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            radius: 22,
            color: _open == i ? c.primarySoft : c.surface,
            onTap: () => setState(() => _open = _open == i ? -1 : i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(_faq[i].$1, style: ZT.labelL.copyWith(color: c.text))),
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: _open == i ? ZC.primary : c.surface2, shape: BoxShape.circle),
                  child: Icon(_open == i ? LucideIcons.minus : LucideIcons.plus,
                      size: 15, color: _open == i ? Colors.white : c.text2),
                ),
              ]),
              if (_open == i) ...[
                const SizedBox(height: 8),
                Text(_faq[i].$2, style: ZT.bodyS.copyWith(color: c.text2)),
              ],
            ]),
          ),
      ]),
    );
  }
}

// ----------------------------------------------------------- payment history

class V2PaymentHistory extends StatefulWidget {
  const V2PaymentHistory({super.key});
  @override
  State<V2PaymentHistory> createState() => _V2PaymentHistoryState();
}

class _V2PaymentHistoryState extends State<V2PaymentHistory> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    context.read<CustomUserProvider>().fetchPaymentsForCurrentUser().whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  static ZTone _tone(String s) {
    final v = s.toLowerCase();
    if (v.contains('refund')) return ZTone.neutral;
    if (v.contains('pend')) return ZTone.warning;
    if (v.contains('fail')) return ZTone.error;
    return ZTone.success;
  }

  static String _label(String s) => s.isEmpty ? 'Paid' : '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final pays = [...context.watch<CustomUserProvider>().payments]
      ..sort((a, b) => b.paymentDate.toDate().compareTo(a.paymentDate.toDate()));
    final now = DateTime.now();
    final month = pays.where((p) {
      final d = p.paymentDate.toDate();
      return d.year == now.year && d.month == now.month && _tone(p.paymentStatus) == ZTone.success;
    }).toList();
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    final groups = <String, List<Payment>>{};
    for (final p in pays) {
      final d = p.paymentDate.toDate();
      groups.putIfAbsent('${months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}', () => []).add(p);
    }
    return ZPlainScaffold(
      child: ListView(padding: const EdgeInsets.only(bottom: 60), children: [
        const ZTopBar(title: 'Payment history'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: ZAurora(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Spent this month', style: ZT.labelM.copyWith(color: c.heroTextMuted)),
                      const SizedBox(height: 10),
                      Text(rs(month.fold<double>(0, (a, p) => a + p.amount)),
                          style: ZT.displayL.copyWith(color: ZC.heroText)),
                      const SizedBox(height: 6),
                      Text('${month.length} payments \u00b7 ${months[now.month - 1]}',
                          style: ZT.bodyS.copyWith(color: c.heroTextMuted)),
                    ]),
                  ),
                  const ZCircle(LucideIcons.wallet, glass: true, size: 40),
                ]),
              ),
            ),
          ),
        ),
        if (_loading && pays.isEmpty)
          for (var i = 0; i < 3; i++)
            const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 0), child: ZSkeleton(height: 72, radius: 22))
        else if (pays.isEmpty)
          const ZEmpty(
              icon: LucideIcons.receipt,
              title: 'No payments yet',
              body: 'Payments you make on ZING will be listed here.',
              top: 24)
        else
          for (final g in groups.entries) ...[
            ZOverline(g.key),
            for (final p in g.value)
              ZCard(
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                padding: const EdgeInsets.all(14),
                radius: 22,
                child: Row(children: [
                  const ZIconTile(LucideIcons.receipt, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('PAY-${p.paymentId.replaceAll('-', '').toUpperCase().substring(0, p.paymentId.length < 5 ? p.paymentId.length : 5)}',
                          style: ZT.labelL.copyWith(color: c.text)),
                      const SizedBox(height: 2),
                      Text('${p.items.isEmpty ? 'Payment' : p.items} \u00b7 ${shortDate(p.paymentDate.toDate())}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text3)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(rs(p.amount), style: ZT.priceM.copyWith(color: c.text)),
                    const SizedBox(height: 4),
                    ZPill(_label(p.paymentStatus), tone: _tone(p.paymentStatus), dot: false),
                  ]),
                ]),
              ),
          ],
      ]),
    );
  }
}
