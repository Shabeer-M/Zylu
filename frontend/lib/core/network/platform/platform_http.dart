// Platform-specific HTTP pieces, chosen at compile time (ADR-005 §6).
export 'platform_http_stub.dart'
    if (dart.library.io) 'platform_http_io.dart'
    if (dart.library.js_interop) 'platform_http_web.dart';
