import 'package:flutter/widgets.dart';

/// Before `runApp`. Takes over the back button and the address bar.
void startWebFrame() {}

/// Whether there is a page or a sheet to go back from. Set by the app.
set webCanGoBack(bool Function() value) {}

/// Whether this browser can tap the finger.
bool get webVibrates => true;

/// How this browser describes itself.
String get webUserAgent => '';

/// Keeps the look chosen in the app for the picture shown while it starts.
void rememberWebLook(String mode) {}

/// The colour of the strip behind the clock on an iPhone's home screen.
void paintWebBar(Color color) {}

/// Lets the page talk to [hosts], names only, and to nobody else besides this
/// website. True when that holds only from the next start of the page.
bool allowWebHosts(Iterable<String> hosts) => false;

/// Whether the page that is open now may talk to [host].
bool webMayReach(String host) => true;

/// Starts the page again.
void restartWebPage() {}

/// Gives a file to the phone: the share sheet, or the calendar.
Future<bool> openWebFile(String name, String type, String text) async => false;

class WebFrame extends StatelessWidget {
  const WebFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
