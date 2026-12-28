/// The few things a phone and a browser do differently.
library;

export 'device_phone.dart' if (dart.library.js_interop) 'device_web.dart';
