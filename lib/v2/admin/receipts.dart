// Admin v2 · Payment receipts: owners upload a photo of their bank transfer
// from Renew access. Admins check it here; approving turns the store on for
// 30 days (review_payment_receipt in migration 0011).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../kit/kit.dart';
import 'admin_data.dart';
import 'shell.dart';

class V2AdminReceipts extends StatelessWidget {
  const V2AdminReceipts({super.key});
  @override
  Widget build(BuildContext context) {
    final d = context.watch<AdminData>();
    final pending = d.pendingReceipts;
    final done = d.receipts.where((r) => !r.pending).take(30).toList();
    return ZHeroScaffold(
      onRefresh: d.loadReceipts,
      hero: const ZTopBar(
          glass: true,
          over: 'Accounts & money',
          title: 'Payment receipts',
          sub: 'Approve a receipt to turn the owner\u2019s store on for 30 days.',
          bottomPad: 36),
      body: [
        if (d.receipts.isEmpty)
          const ZEmpty(
            icon: LucideIcons.fileText,
            title: 'No receipts yet',
            body: 'When a store owner uploads a bank transfer receipt it shows up here.',
          )
        else ...[
          ZSection('Waiting for you', sub: pending.isEmpty ? 'All caught up' : '${pending.length} to check', top: 16),
          if (pending.isNotEmpty) ZGroup([for (final r in pending) _row(context, d, r)]),
          if (done.isNotEmpty) ...[
            const ZSection('Checked'),
            ZGroup([for (final r in done) _row(context, d, r)]),
          ],
        ],
      ],
    );
  }

  Widget _row(BuildContext context, AdminData d, AdminReceipt r) {
    final u = d.user(r.userId);
    final store = d.storeOf(r.userId);
    final tone = r.pending
        ? ZTone.warning
        : r.status == 'Approved'
            ? ZTone.success
            : ZTone.error;
    return ZRow(
      LucideIcons.fileText,
      store?.name ?? u?.name ?? 'Store owner',
      sub: '${rs(r.amount)} \u00b7 ${ago(r.at)}',
      trailing: ZPill(r.pending ? 'To check' : r.status, tone: tone, dot: false),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider.value(value: d, child: V2ReceiptReview(receipt: r)))),
    );
  }
}

class V2ReceiptReview extends StatefulWidget {
  const V2ReceiptReview({super.key, required this.receipt});
  final AdminReceipt receipt;
  @override
  State<V2ReceiptReview> createState() => _V2ReceiptReviewState();
}

class _V2ReceiptReviewState extends State<V2ReceiptReview> {
  late final Future<String> _url = AdminData.i.receiptUrl(widget.receipt);
  bool _busy = false;

  Future<void> _decide(bool approve) async {
    var reason = '';
    if (!approve) {
      final r = await _askReason();
      if (r == null) return;
      reason = r;
    }
    setState(() => _busy = true);
    try {
      await AdminData.i.reviewReceipt(widget.receipt, approve, reason: reason);
      if (!mounted) return;
      zToast(context, approve ? 'Approved. The store is live for 30 days.' : 'Rejected. The owner was told why.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) zToast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askReason() {
    final ctl = TextEditingController();
    return showZSheet<String>(context,
        title: 'Why are you rejecting it?',
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
              ZField(
                label: 'Reason for the owner',
                hint: 'e.g. Amount does not match, photo is blurry',
                controller: ctl,
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              ZButton('Reject receipt', kind: ZBtnKind.danger, onPressed: () => Navigator.pop(ctx, ctl.text)),
              const SizedBox(height: 8),
              ZButton('Cancel', kind: ZBtnKind.muted, onPressed: () => Navigator.pop(ctx)),
            ]));
  }

  @override
  Widget build(BuildContext context) {
    final c = ZC.of(context);
    final r = widget.receipt;
    final d = AdminData.i;
    final u = d.user(r.userId);
    final store = d.storeOf(r.userId);
    return ZHeroScaffold(
      hero: ZTopBar(
          glass: true,
          over: 'Payment receipt',
          title: store?.name ?? u?.name ?? 'Store owner',
          sub: 'Sent ${dayMonthYear(r.at)}',
          bottomPad: 36),
      body: [
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: FutureBuilder<String>(
              future: _url,
              builder: (context, s) {
                if (s.hasError) {
                  return Container(
                    height: 220,
                    color: c.surface2,
                    alignment: Alignment.center,
                    child: Text('Could not load the photo.', style: ZT.bodyS.copyWith(color: c.text2)),
                  );
                }
                if (!s.hasData) {
                  return Container(
                      height: 320,
                      color: c.surface2,
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator());
                }
                return InteractiveViewer(child: ZPhoto(s.data!, height: 420, width: double.infinity));
              },
            ),
          ),
        ),
        const ZSection('Details'),
        ZGroup([
          ZRow(LucideIcons.banknote, 'Amount', value: rs(r.amount), chevron: false),
          ZRow(LucideIcons.user, 'Owner', value: u?.name ?? '-', chevron: false),
          if (u != null && u.email.isNotEmpty) ZRow(LucideIcons.mail, 'Email', value: u.email, chevron: false),
          if (r.note != null && r.note!.isNotEmpty) ZRow(LucideIcons.messageSquare, 'Note', sub: r.note, chevron: false),
          ZRow(LucideIcons.badgeCheck, 'Status', value: r.status, chevron: false),
          if (r.reason != null && r.reason!.isNotEmpty)
            ZRow(LucideIcons.circleAlert, 'Reason', sub: r.reason, chevron: false),
        ]),
        if (r.pending)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(children: [
              ZButton('Approve and turn store on',
                  icon: LucideIcons.check, loading: _busy, onPressed: _busy ? null : () => _decide(true)),
              const SizedBox(height: 10),
              ZButton('Reject', kind: ZBtnKind.outline, icon: LucideIcons.x, onPressed: _busy ? null : () => _decide(false)),
            ]),
          ),
      ],
    );
  }
}
