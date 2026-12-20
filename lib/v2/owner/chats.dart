// Store owner v2 · Customer chats: the store's chat list (the chat screen
// itself is the shared V2Chat with asOwner).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../customer/common.dart';
import '../customer/inbox.dart';
import '../kit/kit.dart';
import 'owner_data.dart';

class V2OwnerChats extends StatefulWidget {
  const V2OwnerChats({super.key});
  @override
  State<V2OwnerChats> createState() => _V2OwnerChatsState();
}

class _V2OwnerChatsState extends State<V2OwnerChats> {
  String _q = '';
  Object? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      await OwnerData.i.loadChats();
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<OwnerData>();
    final c = ZC.of(context);
    final q = _q.toLowerCase();
    final list = d.chats
        .where((ch) =>
            q.isEmpty || (ch.customer?.name ?? '').toLowerCase().contains(q) || ch.last.toLowerCase().contains(q))
        .toList();
    final today = d.chats.where((ch) => DateUtils.isSameDay(ch.at, DateTime.now())).length;
    return ZHeroScaffold(
      onRefresh: _reload,
      hero: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ZTopBar(
          glass: true,
          over: d.store?.name,
          title: 'Customer chats',
          sub: d.chats.isEmpty ? 'No conversations yet' : '${d.chats.length} conversations \u00b7 $today today',
          bottomPad: d.chats.isEmpty ? 28 : 14,
        ),
        if (d.chats.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Container(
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
                    onChanged: (v) => setState(() => _q = v),
                    style: ZT.bodyM.copyWith(color: Colors.white),
                    cursorColor: Colors.white,
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      hintText: 'Search customers or messages',
                      hintStyle: ZT.bodyM.copyWith(color: Colors.white70),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ]),
      body: [
        const SizedBox(height: 12),
        if (_error != null)
          ZErrorState(body: friendlyError(_error!), onRetry: _reload)
        else if (d.chats.isEmpty)
          const ZEmpty(
              icon: LucideIcons.messageCircle,
              title: 'No chats yet',
              body: 'When customers message your store, the conversations show up here.')
        else
          ZCard(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              for (final ch in list)
                InkWell(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => V2Chat(
                            chatId: ch.id,
                            storeId: d.store!.id!,
                            title: ch.customer?.name ?? 'Customer',
                            photo: ch.customer?.profileImageUrl ?? '',
                            customerId: ch.customerId,
                            asOwner: true)));
                    _reload();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(children: [
                      ZAvatar(name: ch.customer?.name ?? 'Customer', url: ch.customer?.profileImageUrl, size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ch.customer?.name ?? 'Customer', style: ZT.labelL.copyWith(color: c.text)),
                          Text(ch.last.startsWith('${ch.id}/') ? 'Photo' : ch.last,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: ZT.bodyS.copyWith(color: c.text2)),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Text(
                          DateUtils.isSameDay(ch.at, DateTime.now())
                              ? shortDate(ch.at).split(', ').last
                              : shortDate(ch.at, time: false),
                          style: ZT.caption.copyWith(color: c.text3)),
                    ]),
                  ),
                ),
            ]),
          ),
      ],
    );
  }
}
