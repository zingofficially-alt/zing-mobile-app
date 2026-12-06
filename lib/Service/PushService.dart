import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zing/config/env.dart';

/// Phone push notifications through Firebase Cloud Messaging.
///
/// The phone's FCM token is saved in Supabase (`register_device`) while the
/// user is signed in and the Settings switch is on. The database sends every
/// new notification and chat message to the Node API, which pushes it to the
/// saved tokens (0010_push_notifications.sql, server/src/push.js).
///
/// Push is skipped when the FIREBASE_* values are missing from `.env`, so the
/// app still builds and runs without a Firebase project.
class PushService {
  PushService._();

  static const _key = 'push_enabled';
  static bool _ready = false;
  static String? _registeredToken;
  static StreamSubscription<String>? _refreshSub;
  static StreamSubscription<AuthState>? _authSub;

  static bool get isConfigured =>
      !kIsWeb &&
      Env.firebaseApiKey.isNotEmpty &&
      Env.firebaseProjectId.isNotEmpty &&
      Env.firebaseSenderId.isNotEmpty &&
      (Platform.isIOS ? Env.firebaseIosAppId.isNotEmpty : Env.firebaseAndroidAppId.isNotEmpty);

  static Future<bool> isEnabled() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_key) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// The Settings switch. Off removes this phone from the user's devices.
  static Future<void> setEnabled(bool value) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_key, value);
    } catch (_) {
      // Preference is a convenience; ignore storage failures.
    }
    if (value) {
      await _register();
    } else {
      await unregister();
    }
  }

  /// Call once after Supabase is initialised. Registers on sign-in.
  static Future<void> init() async {
    if (!isConfigured || _ready) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: Env.firebaseApiKey,
          appId: Platform.isIOS ? Env.firebaseIosAppId : Env.firebaseAndroidAppId,
          messagingSenderId: Env.firebaseSenderId,
          projectId: Env.firebaseProjectId,
          iosBundleId: Env.firebaseIosBundleId.isEmpty ? null : Env.firebaseIosBundleId,
        ),
      );
      // Show pushes as banners on iOS while the app is open too.
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
          alert: true, badge: true, sound: true);
      _ready = true;
    } catch (e) {
      debugPrint('Push disabled: $e');
      return;
    }

    _refreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((_) => _register());
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.initialSession) {
        _register();
      } else if (s.event == AuthChangeEvent.signedOut) {
        _registeredToken = null;
      }
    });
  }

  static Future<void> _register() async {
    if (!_ready || Supabase.instance.client.auth.currentUser == null) return;
    if (!await isEnabled()) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await Supabase.instance.client.rpc('register_device', params: {
        'p_token': token,
        'p_platform': Platform.isIOS ? 'ios' : 'android',
      });
      _registeredToken = token;
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// Removes this phone from the signed-in user. Call before signing out.
  static Future<void> unregister() async {
    if (!_ready) return;
    try {
      final token = _registeredToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null && Supabase.instance.client.auth.currentUser != null) {
        await Supabase.instance.client.rpc('unregister_device', params: {'p_token': token});
      }
    } catch (e) {
      debugPrint('Push unregister failed: $e');
    }
    _registeredToken = null;
  }

  static Future<void> dispose() async {
    await _refreshSub?.cancel();
    await _authSub?.cancel();
  }
}
