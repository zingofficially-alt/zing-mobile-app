import 'package:web/web.dart' as web;

/// Drops the one-time code or error from the address, so a refresh or a shared
/// link does not repeat it.
void clearAuthParams() {
  web.window.history.replaceState(web.window.history.state, '', web.window.location.pathname);
}
