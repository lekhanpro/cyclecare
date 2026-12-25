# Security Policy

CycleCare handles sensitive personal health data. Records are stored on the
device (see [README.md → Privacy](README.md#privacy)). The encrypted store, the
app lock, backup files and partner sharing are all security boundaries worth
reporting issues against.

## How data is protected

| Part | What it does | Where |
| --- | --- | --- |
| Records at rest (Android, iOS) | Each preference is its own AES-256-GCM file. File names are keyed hashes. The random 256-bit key is wrapped by the Android Keystore or kept in the iOS Keychain | `lib/core/storage/` |
| Move from plain text | Written, read back and compared before the plain text is deleted. Tests stop it at every step | `encrypted_preferences_store.dart` |
| App lock PIN | Argon2id (19 MiB, 2 passes), random salt, kept in secure storage. Waits after wrong tries grow from 30 seconds to an hour and survive restarts | `security_service.dart`, `secret_hasher.dart` |
| Screen contents | `FLAG_SECURE` while the app lock or "Hide in recent apps" is on | `privacy_screen_sync.dart` |
| Backup file | Optional passphrase: Argon2id, then AES-256-GCM with an authenticated header. PIN, keys, assistant credentials and partner data are never in it | `full_backup.dart` |
| Erase everything | Deletes the key first, then records, secure storage, notifications, widget text and caches. An interrupted erase finishes at the next start | `erase_service.dart` |

### Known limits

- A PIN has at most a million values. The hash slows guessing down, but what
  protects it is the keystore, not the hash.
- The app lock protects against someone holding the phone. It does not protect
  against a rooted or compromised phone, where the app itself can be read while
  it runs.
- The wait after wrong PINs uses the phone's clock. Setting the clock forward
  shortens it.
- With "Forgotten PIN help" on, anyone who knows the phone's screen lock can set
  a new PIN. It can be turned off.
- Home screen widget text is stored unencrypted, because the launcher draws it
  while the app is closed. With the app lock or discreet widgets on it holds no
  cycle details.
- If the phone's keystore refuses to work, records stay in the app's private
  storage without this extra encryption. Settings says so, and every start tries
  again.
- Backups made without a passphrase, and CSV and PDF exports, are readable by
  anyone who has the file.

## Supported Versions

Only the latest published release receives security fixes.

| Version | Supported |
| --- | --- |
| Latest release (see [Releases](https://github.com/lekhanpro/cyclecare/releases)) | ✅ |
| Older releases | ❌ |

## Reporting a Vulnerability

**Do not open a public GitHub issue for a security vulnerability.**

Report privately using one of these methods, in order of preference:

1. [GitHub Security Advisories](https://github.com/lekhanpro/cyclecare/security/advisories/new)
   for this repository (preferred — keeps the report private until resolved).
2. Open a regular issue titled only "Security contact requested" with no
   details, and the maintainer will follow up for a private channel.

Please include:
- A description of the vulnerability and its potential impact
- Steps to reproduce, or a proof of concept
- The affected version/commit

## What to expect

- Acknowledgement within a few days.
- An assessment of severity and, if confirmed, a fix targeted for the next
  release. This is a solo-maintained project without a dedicated security
  team, so response times are best-effort rather than SLA-backed.
- Credit in the release notes if you'd like it, once the fix ships.

## Scope

In scope:
- The Flutter app in `lib/` (encrypted storage, app lock, backup files, erase,
  partner sharing)
- The GitHub Actions workflows in `.github/workflows/`
- The Supabase Edge Functions in `supabase/functions/` (not called by the
  current client, but still live code)

Out of scope:
- Denial of service against your own local device
- Issues that require physical access to an unlocked, unencrypted device
- Third-party dependencies — please report those upstream (though a heads-up
  here is still appreciated if CycleCare is affected)
