/// Not supported outside the web build: returns false so the caller falls back to copying the link.
bool openInNewTab(String url) => false;

/// Whether [openInNewTab] can work on this platform.
bool get canOpenInNewTab => false;
