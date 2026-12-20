// Loads what Google Maps needs before the first map is built. Only the web
// needs anything: Android and iOS take the key from their native config.
export 'maps_loader_stub.dart' if (dart.library.js_interop) 'maps_loader_web.dart';
