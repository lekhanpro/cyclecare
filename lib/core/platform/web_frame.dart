/// What the web version needs from the page around it: the edges of the screen,
/// the back button, the text size, whom it may talk to. On phones with the real
/// app every call does nothing and [WebFrame] is its child.
library;

export 'web/web_frame_stub.dart'
    if (dart.library.js_interop) 'web/web_frame_web.dart';
