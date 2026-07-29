export 'geography_connection_stub.dart'
    if (dart.library.ffi) 'geography_connection_native.dart'
    if (dart.library.js_interop) 'geography_connection_web.dart';
