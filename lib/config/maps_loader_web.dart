import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Adds the Maps JavaScript API to the page. Done from here rather than in
/// web/index.html so the key stays in .env and out of git.
Future<void> loadGoogleMaps(String apiKey) {
  if (apiKey.isEmpty) return Future.value();
  final done = Completer<void>();
  void finish(web.Event _) {
    if (!done.isCompleted) done.complete();
  }

  final script = web.HTMLScriptElement()
    ..src = 'https://maps.googleapis.com/maps/api/js?key=${Uri.encodeQueryComponent(apiKey)}'
    ..onload = finish.toJS
    ..onerror = finish.toJS;
  web.document.head!.appendChild(script);
  return done.future.timeout(const Duration(seconds: 5), onTimeout: () {});
}
