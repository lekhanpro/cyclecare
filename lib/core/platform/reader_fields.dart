/// Text boxes for people who use a screen reader in a browser.
library;

export 'reader_fields_stub.dart'
    if (dart.library.js_interop) 'reader_fields_web.dart';
