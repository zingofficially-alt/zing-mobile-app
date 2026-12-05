import 'package:supabase_flutter/supabase_flutter.dart';

/// Records that the signed-in user is active (profiles.last_active_at), which
/// the other side of a chat sees as "Last seen ...". At most once a minute.
class PresenceService {
  PresenceService._();

  static DateTime? _lastPing;

  static Future<void> ping() async {
    final db = Supabase.instance.client;
    if (db.auth.currentUser == null) return;
    final now = DateTime.now();
    if (_lastPing != null && now.difference(_lastPing!) < const Duration(minutes: 1)) return;
    _lastPing = now;
    try {
      await db.rpc('touch_last_active');
    } catch (_) {
      // Presence is a nicety; never fail the caller.
    }
  }
}
