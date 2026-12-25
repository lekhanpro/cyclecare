import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;

/// The partner server this build was made for.
///
/// Set at build time with `--dart-define=PARTNER_URL=…` and
/// `--dart-define=PARTNER_KEY=…`. Without both, [valid] is false and the app
/// offers one-off codes only; nobody is ever asked for a server address. The
/// key is the project's public one: what protects data is the row rules, the
/// function grants and the encryption, not this key.
class PartnerServerConfig {
  const PartnerServerConfig(this.url, this.publicKey);

  static const bundled = PartnerServerConfig(
    String.fromEnvironment('PARTNER_URL'),
    String.fromEnvironment('PARTNER_KEY'),
  );

  final String url;
  final String publicKey;

  /// The address without a trailing slash.
  String get origin => url.replaceAll(RegExp(r'/+$'), '');

  bool get valid => isValid(allowLocalHttp: kDebugMode);

  /// Plain http is accepted only for the test server on this computer, and only
  /// in debug builds.
  bool isValid({required bool allowLocalHttp}) {
    final u = Uri.tryParse(url);
    if (u == null || u.host.isEmpty || u.userInfo.isNotEmpty) return false;
    if (u.path.isNotEmpty && u.path != '/' || u.hasQuery || u.hasFragment) {
      return false;
    }
    final local =
        allowLocalHttp &&
        u.scheme == 'http' &&
        const {'10.0.2.2', 'localhost', '127.0.0.1'}.contains(u.host);
    if (u.scheme != 'https' && !local) return false;
    return publicKey.trim().isNotEmpty &&
        !publicKey.startsWith('sb_secret_') &&
        !_isServiceRole(publicKey);
  }

  /// A service-role key would bypass every rule on the server, so a build that
  /// was given one by mistake refuses to use it.
  static bool _isServiceRole(String key) {
    try {
      final parts = key.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'service_role';
    } catch (_) {
      return false;
    }
  }
}
