// Admin v2 data: every account, store, order and payment, plus the admin
// actions (owner requests, store access, roles, visibility, fee). Calls throw
// so the screens can show errors.
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/Modal/CoustomUser.dart';
import 'package:zing/Service/ApiClient.dart';

class AdminData extends ChangeNotifier {
  AdminData._();
  static final AdminData i = AdminData._();
  SupabaseClient get _db => Supabase.instance.client;

  List<CustomUser> users = [];
  List<Store> stores = [];
  List<Orders> orders = [];
  /// Latest payment per user id.
  Map<String, Payment> lastPayment = {};
  Map<String, DateTime> joined = {};
  Map<String, DateTime> lastActive = {};
  double fee = 0;
  String currency = 'LKR';

  bool loading = true;
  Object? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final res = await Future.wait([
        _db.from('profiles').select().order('created_at', ascending: false),
        _db.from('stores').select(kStoreSelect),
        _db.from('orders').select(Orders.select).order('placed_at', ascending: false).limit(500),
        _db.from('payments').select().order('paid_at', ascending: false),
        _db.from('app_settings').select().eq('id', 'default').maybeSingle(),
      ]);
      final profileRows = res[0] as List;
      users = profileRows.map((r) => CustomUser.fromRow(r)).toList();
      joined = {
        for (final r in profileRows)
          if (r['created_at'] != null) r['id'] as String: DateTime.parse(r['created_at']).toLocal()
      };
      lastActive = {
        for (final r in profileRows)
          if (r['last_active_at'] != null) r['id'] as String: DateTime.parse(r['last_active_at']).toLocal()
      };
      final storeRows = res[1] as List;
      await fillStoreOwners(storeRows);
      stores = storeRows.map((r) => Store.fromRow(r)).toList();
      orders = (res[2] as List).map((r) => Orders.fromRow(r)).toList();
      lastPayment = {};
      for (final r in res[3] as List) {
        final uid = r['user_id'] as String?;
        if (uid != null && !lastPayment.containsKey(uid)) lastPayment[uid] = Payment.fromRow(r);
      }
      final s = res[4] as Map<String, dynamic>?;
      fee = (s?['registration_amount'] as num?)?.toDouble() ?? 0;
      currency = (s?['currency'] as String?) ?? 'LKR';
    } catch (e) {
      error = e;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  // ------------------------------------------------------------- lookups

  CustomUser? user(String id) => users.where((u) => u.id == id).firstOrNull;
  Store? storeOf(String ownerId) => stores.where((s) => s.owner.id == ownerId).firstOrNull;
  List<Orders> ordersOf(String userId) => orders.where((o) => o.userId == userId).toList();

  List<CustomUser> get requests => users.where((u) => u.ownerRequested && u.role == 'User').toList();

  DateTime? accessUntil(String ownerId) =>
      lastPayment[ownerId]?.paymentDate.toDate().add(const Duration(days: CustomUser.accessDays));

  /// live / waiting (registered, fee not paid) / expired / hidden
  String storeState(Store s) {
    final o = user(s.owner.id);
    if (!s.isActive && (o?.storeAccess ?? false)) return 'hidden';
    if (o != null && !o.storeAccess) return lastPayment.containsKey(o.id) ? 'expired' : 'waiting';
    if (!s.isActive) return 'hidden';
    return 'live';
  }

  List<Orders> get pendingOld =>
      orders.where((o) => o.status == OrderStatus.pending && DateTime.now().difference(o.placedAt.toDate()).inHours >= 24).toList();

  // -------------------------------------------------------------- actions

  Future<void> reviewRequest(CustomUser u, bool approve) async {
    await _db.rpc('review_owner_request', params: {'p_user_id': u.id, 'p_approve': approve});
    await load();
  }

  Future<void> setAccess(CustomUser u, bool on) async {
    await _db.rpc('set_store_access', params: {'p_user_id': u.id, 'p_access': on});
    await load();
  }

  Future<void> setRole(CustomUser u, String role) async {
    await _db.from('profiles').update({'role': role}).eq('id', u.id);
    await load();
  }

  Future<void> setStoreVisible(Store s, bool on) async {
    await _db.from('stores').update({'is_active': on}).eq('id', s.id!);
    await load();
  }

  Future<void> deleteUser(CustomUser u) async {
    await ApiClient.delete('/users/${u.id}');
    users.removeWhere((x) => x.id == u.id);
    notifyListeners();
  }

  Future<void> addUser({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    await ApiClient.post('/admin/users', {
      'email': email,
      'password': password,
      'name': name,
      'phone_number': phone,
      'role': role,
    });
    await load();
  }

  Future<void> setFee(double amount) async {
    await _db.from('app_settings').update({'registration_amount': amount}).eq('id', 'default');
    fee = amount;
    notifyListeners();
  }

  Future<void> cancelOrder(Orders o) async {
    await _db.from('orders').update({'status': OrderStatus.cancelled}).eq('id', o.id);
    await load();
  }
}
