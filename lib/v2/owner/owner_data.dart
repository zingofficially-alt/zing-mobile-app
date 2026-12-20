// Store owner v2 data: the owner's store, products, orders and chats, loaded
// straight from Supabase. Unlike the older providers these calls throw, so
// the screens can show the error and loading states from the design.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/StorageService.dart';

/// Where the signed-in account stands on the way to a live store.
enum OwnerStage {
  signedOut,
  /// Asked to become an owner at sign-up; an admin has not decided yet.
  requestPending,
  /// A plain customer account that never asked.
  notOwner,
  /// Owner, but the registration fee is not paid / access has run out.
  needsAccess,
  /// Owner with access, no store yet.
  noStore,
  /// Owner with access and a store.
  ready,
}

class OwnerChat {
  OwnerChat(this.id, this.customerId, this.last, this.at, {this.customer});
  final String id, customerId, last;
  final DateTime at;
  CustomUser? customer;
}

/// A bank transfer receipt the owner sent from the app (payment_receipts).
class OwnerReceipt {
  OwnerReceipt.fromRow(Map<String, dynamic> r)
      : id = r['id'].toString(),
        status = (r['status'] as String?) ?? 'Pending',
        reason = r['reject_reason'] as String?,
        amount = ((r['amount'] as num?) ?? 0).toDouble(),
        at = DateTime.parse(r['created_at'] as String).toLocal();
  final String id, status;
  final String? reason;
  final double amount;
  final DateTime at;
  bool get pending => status == 'Pending';
  bool get rejected => status == 'Rejected';
}

class OwnerData extends ChangeNotifier {
  OwnerData._();
  static final OwnerData i = OwnerData._();

  SupabaseClient get _db => Supabase.instance.client;

  CustomUser? user;
  Store? store;
  List<Product> products = [];
  List<Orders> orders = [];
  List<OwnerChat> chats = [];
  DateTime? lastPaidAt;
  double registrationFee = 0;
  String currency = 'LKR';
  /// The newest receipt the owner sent, if any.
  OwnerReceipt? receipt;

  bool loading = true;
  Object? error;

  OwnerStage get stage {
    final u = user;
    if (u == null) return OwnerStage.signedOut;
    if (!u.isOwner && !u.isAdmin) return u.ownerRequested ? OwnerStage.requestPending : OwnerStage.notOwner;
    if (!u.storeAccess && !u.isAdmin) return OwnerStage.needsAccess;
    return store == null ? OwnerStage.noStore : OwnerStage.ready;
  }

  /// Days of access left from the latest payment (30-day periods).
  int? get daysLeft {
    final p = lastPaidAt;
    if (p == null) return null;
    final r = p.add(const Duration(days: CustomUser.accessDays)).difference(DateTime.now());
    return r.isNegative ? 0 : (r.inMinutes / (24 * 60)).ceil();
  }

  DateTime? get accessEnds => lastPaidAt?.add(const Duration(days: CustomUser.accessDays));

  /// Loads everything the owner screens need.
  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid == null) {
        user = null;
        store = null;
        return;
      }
      final row = await _db.from('profiles').select().eq('id', uid).single();
      user = CustomUser.fromRow(row);
      final s = await _db.from('stores').select(kStoreSelect).eq('owner_id', uid).order('created_at').limit(1);
      if ((s as List).isNotEmpty) {
        await fillStoreOwners([s.first]);
        store = Store.fromRow(s.first);
      } else {
        store = null;
      }
      final pay = await _db
          .from('payments')
          .select('paid_at')
          .eq('user_id', uid)
          .order('paid_at', ascending: false)
          .limit(1);
      lastPaidAt = (pay as List).isEmpty ? null : DateTime.parse(pay.first['paid_at']).toLocal();
      final settings = await _db.from('app_settings').select().eq('id', 'default').maybeSingle();
      registrationFee = ((settings?['registration_amount']) as num?)?.toDouble() ?? 0;
      currency = (settings?['currency'] as String?) ?? 'LKR';
      await loadReceipt(notify: false);
      if (store != null) {
        await Future.wait([loadProducts(notify: false), loadOrders(notify: false), loadChats(notify: false)]);
      }
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    user = null;
    store = null;
    products = [];
    orders = [];
    chats = [];
    loading = true;
  }

  // ------------------------------------------------------------------ store

  // ---------------------------------------------------------------- receipts

  Future<void> loadReceipt({bool notify = true}) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final r = await _db
          .from('payment_receipts')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(1);
      receipt = (r as List).isEmpty ? null : OwnerReceipt.fromRow(r.first);
    } on PostgrestException {
      // The receipts table comes with migration 0011. Until it is applied the
      // screen falls back to the WhatsApp / email rows.
      receipt = null;
    }
    if (notify) notifyListeners();
  }

  /// Uploads the receipt photo to the private payment-receipts bucket and
  /// queues it for an admin to check.
  Future<void> sendReceipt(File f, {String note = ''}) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw const AuthException('Sign in again to send your receipt.');
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage
        .from('payment-receipts')
        .upload(path, f, fileOptions: const FileOptions(contentType: 'image/jpeg'));
    try {
      await _db.from('payment_receipts').insert({
        'amount': registrationFee,
        'image_path': path,
        if (store?.id != null) 'store_id': store!.id,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      });
    } on PostgrestException catch (e) {
      await _db.storage.from('payment-receipts').remove([path]).catchError((_) => <FileObject>[]);
      if (e.code == '23505') {
        throw Exception('You already have a receipt waiting to be checked.');
      }
      rethrow;
    }
    await loadReceipt();
  }

  Future<String> uploadStorePhoto(File f) =>
      StorageService.uploadFile(Buckets.store, 'stores/${DateTime.now().millisecondsSinceEpoch}.jpg', f);

  Future<void> saveStore(Store s) async {
    if (s.id == null || s.id!.isEmpty) {
      await _db.from('stores').insert(s.toRow()..remove('id'));
    } else {
      await _db
          .from('stores')
          .update(s.toRow()
            ..remove('id')
            ..remove('owner_id'))
          .eq('id', s.id!);
    }
    await load();
  }

  Future<void> deleteStore() async {
    final id = store?.id;
    if (id == null) return;
    await _db.from('stores').delete().eq('id', id);
    store = null;
    products = [];
    orders = [];
    chats = [];
    notifyListeners();
  }

  // --------------------------------------------------------------- products

  Future<void> loadProducts({bool notify = true}) async {
    final id = store?.id;
    if (id == null) return;
    final rows = await _db.from('products').select().eq('store_id', id).order('created_at', ascending: false);
    products = (rows as List).map((r) => Product.fromRow(r)).toList();
    if (notify) notifyListeners();
  }

  Future<String> uploadProductPhoto(File f) => StorageService.uploadFile(
      Buckets.product, 'products/${DateTime.now().millisecondsSinceEpoch}.jpg', f);

  Future<void> saveProduct(Product p) async {
    final sid = store!.id!;
    if (p.id.isEmpty) {
      await _db.from('products').insert(p.toRow(sid)..remove('id'));
    } else {
      await _db.from('products').update(p.toRow(sid)..remove('id')).eq('id', p.id);
    }
    await loadProducts();
  }

  Future<void> setStock(Product p, int qty) async {
    await _db.from('products').update({'quantity': qty}).eq('id', p.id);
    await loadProducts();
  }

  Future<void> setAvailable(Product p, bool on) async {
    await _db.from('products').update({'is_available': on}).eq('id', p.id);
    await loadProducts();
  }

  Future<void> deleteProduct(Product p) async {
    await _db.from('products').delete().eq('id', p.id);
    products.removeWhere((x) => x.id == p.id);
    notifyListeners();
  }

  // ----------------------------------------------------------------- orders

  Future<void> loadOrders({bool notify = true}) async {
    final id = store?.id;
    if (id == null) return;
    final rows =
        await _db.from('orders').select(Orders.select).eq('store_id', id).order('placed_at', ascending: false);
    orders = (rows as List).map((r) => Orders.fromRow(r)).toList();
    if (notify) notifyListeners();
  }

  /// Moves an order to [status]. The database allows only the next step or
  /// a cancellation (guard_order_update) and records the history.
  Future<void> setStatus(Orders o, String status) async {
    await _db.from('orders').update({'status': status}).eq('id', o.id);
    await loadOrders();
  }

  // ------------------------------------------------------------------ chats

  Future<void> loadChats({bool notify = true}) async {
    final id = store?.id;
    if (id == null) return;
    final rows = await _db
        .from('chats')
        .select('id, user_id, last_message, last_updated')
        .eq('store_id', id)
        .order('last_updated', ascending: false);
    final list = (rows as List)
        .map((r) => OwnerChat(r['id'], r['user_id'], r['last_message'] ?? '',
            DateTime.tryParse(r['last_updated'] ?? '')?.toLocal() ?? DateTime.now()))
        .toList();
    final ids = list.map((c) => c.customerId).toSet().toList();
    if (ids.isNotEmpty) {
      try {
        final ps = await _db.from('profiles').select().inFilter('id', ids);
        final byId = {for (final p in ps as List) p['id'] as String: CustomUser.fromRow(p)};
        for (final c in list) {
          c.customer = byId[c.customerId];
        }
      } catch (_) {
        // Names fall back to "Customer" when profiles can't be read.
      }
    }
    chats = list;
    if (notify) notifyListeners();
  }

  // ------------------------------------------------------------------ stats

  List<Orders> get liveOrders => orders.where((o) => o.status != OrderStatus.cancelled).toList();

  double get revenue => liveOrders.fold(0, (a, o) => a + o.totalPrice);

  int get customers => liveOrders.map((o) => o.userId).toSet().length;

  /// Revenue per day, Monday to Sunday of this week.
  List<double> get week {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final out = List<double>.filled(7, 0);
    for (final o in liveOrders) {
      final d = o.placedAt.toDate();
      if (d.isBefore(monday)) continue;
      final i = d.difference(monday).inDays;
      if (i >= 0 && i < 7) out[i] += o.totalPrice;
    }
    return out;
  }
}
