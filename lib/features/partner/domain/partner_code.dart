// ─────────────────────────────────────────────────────────────────────────────
// Codes a partner can type or paste
//
//  * `K7QM-4XPD`: a live pairing code. Eight characters of Crockford base32,
//    which has no I, L, O or U, so a mistaken O or I still reads correctly.
//  * `CC1-…`: a one-off snapshot that carries its own data.
//  * `CCLINK-…`: an invitation from 2.4, which no server accepts any more.
//
// People copy the whole chat message, so a code is looked for inside the text.
// ─────────────────────────────────────────────────────────────────────────────

enum PartnerCodeKind { live, snapshot, outdated }

class PartnerCode {
  const PartnerCode(this.kind, this.value);
  final PartnerCodeKind kind;

  /// Canonical: eight characters without a dash, or the full `CC1-…` code.
  final String value;
}

const int pairingCodeLength = 8;

final RegExp _alphabet = RegExp(r'^[0-9A-HJKMNP-TV-Z]+$');
final RegExp _snapshot = RegExp(r'CC1-[A-Za-z0-9_-]+-[0-9A-Fa-f]{8}');
final RegExp _dashed = RegExp(
  r'(?<![A-Za-z0-9])([A-Za-z0-9]{4})\s?[-‐-―]\s?([A-Za-z0-9]{4})(?![A-Za-z0-9])',
);

/// One typed character as the code alphabet reads it, or null if it cannot be
/// part of a code. I and L become 1, O becomes 0.
String? pairingCharacter(String character) {
  final c = switch (character.toUpperCase()) {
    'I' || 'L' => '1',
    'O' => '0',
    final other => other,
  };
  return _alphabet.hasMatch(c) ? c : null;
}

/// Eight canonical characters, or null.
String? normalisePairingCode(String text) {
  final b = StringBuffer();
  for (final c in text.split('')) {
    if (RegExp(r'[A-Za-z0-9]').hasMatch(c)) {
      final read = pairingCharacter(c);
      if (read == null) return null;
      b.write(read);
    }
  }
  return b.length == pairingCodeLength ? b.toString() : null;
}

/// `K7QM4XPD` as `K7QM-4XPD`.
String formatPairingCode(String code) => code.length == pairingCodeLength
    ? '${code.substring(0, 4)}-${code.substring(4)}'
    : code;

/// Finds a code in whatever was typed or pasted. Null when there is none.
PartnerCode? findPartnerCode(String input) {
  if (input.trim().isEmpty || input.length > 16384) return null;
  // Chat apps wrap long codes, so line breaks inside one are ignored.
  final start = input.indexOf('CC1-');
  if (start >= 0) {
    final match = _snapshot.firstMatch(
      input.substring(start).replaceAll(RegExp(r'\s'), ''),
    );
    if (match != null) return PartnerCode(PartnerCodeKind.snapshot, match[0]!);
  }
  if (RegExp('CCLINK-', caseSensitive: false).hasMatch(input)) {
    return const PartnerCode(PartnerCodeKind.outdated, '');
  }
  final whole = normalisePairingCode(input);
  if (whole != null) return PartnerCode(PartnerCodeKind.live, whole);
  // "long-term" also looks like two groups of four. Codes are sent in capitals,
  // so a group written that way wins.
  final found = [
    for (final m in _dashed.allMatches(input))
      if (normalisePairingCode(m[0]!) != null) m[0]!,
  ];
  if (found.isEmpty) return null;
  final best = found.firstWhere(
    (c) => c == c.toUpperCase(),
    orElse: () => found.last,
  );
  return PartnerCode(PartnerCodeKind.live, normalisePairingCode(best)!);
}
