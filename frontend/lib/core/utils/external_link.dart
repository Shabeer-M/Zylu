// Opening a URL in a new browser tab exists only on the web; elsewhere it reports "not supported"
// so the caller can offer "copy link" instead (no url_launcher dependency is needed for that).
export 'external_link_stub.dart' if (dart.library.js_interop) 'external_link_web.dart';
