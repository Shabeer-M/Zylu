import 'package:web/web.dart' as web;

/// Opens [url] in a new browser tab without giving the new page access to this one.
bool openInNewTab(String url) {
  web.window.open(url, '_blank', 'noopener,noreferrer');
  return true;
}

bool get canOpenInNewTab => true;
