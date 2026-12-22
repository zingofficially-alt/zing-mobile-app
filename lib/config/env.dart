import 'package:flutter/foundation.dart' show kIsWeb;

/// Values injected at build time from the project-root `.env` file:
///
///   flutter run --dart-define-from-file=.env
///
/// See `.env.example` for the list of keys. Missing keys are empty strings.
class Env {
  Env._();

  static const googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  /// Supabase project URL and publishable (anon) key. Safe to ship in the app:
  /// Row Level Security protects the data. Never put the service_role key here.
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Base URL of the Node API (Railway), e.g. https://api.zing.ipynb.site
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Firebase project used only for phone push (Cloud Messaging). From the
  /// Firebase console: Project settings > General > Your apps. Leave empty
  /// to build without push.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const firebaseAndroidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosBundleId = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

  /// Deep link Supabase sends users back to after Google / Apple sign-in.
  /// Set it (to [authCallbackUrl]) once the providers are turned on in
  /// Supabase; while empty the social buttons say "not set up yet".
  static const oauthRedirectUrl = String.fromEnvironment('OAUTH_REDIRECT_URL');

  /// The app's own auth deep link (registered in AndroidManifest.xml and
  /// Info.plist). Password reset emails and social sign-in come back here.
  /// Add it under Supabase > Authentication > URL Configuration > Redirect URLs.
  static const defaultAuthCallbackUrl = 'com.zingmarketingmastery.zing://login-callback';

  /// On the web the links come back to the site itself.
  static String get authCallbackUrl => kIsWeb
      ? Uri.base.origin
      : oauthRedirectUrl.isNotEmpty
          ? oauthRedirectUrl
          : defaultAuthCallbackUrl;

  /// Where the confirmation email link lands (served by the API, see
  /// server/src/pages/emailConfirmed.js). The path is unguessable on purpose.
  static const emailConfirmedUrl = 'https://zing.xyz.lk/email-confirmed-379e9ff97b18a29cdc4e';

  static bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
