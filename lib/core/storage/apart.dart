/// Work that phones do on another isolate and with dart:io, in a form that
/// also runs in a browser, which has neither. Results are the same bytes'
/// worth of data on both, so backups and records can move between them.
library;

export 'apart_io.dart' if (dart.library.js_interop) 'apart_web.dart';
