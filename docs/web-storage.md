# How the web version keeps records

For anyone who wants to know what is protected, against whom, and where it stops. The code is in `lib/core/storage/web/`.
On phones with the installed Android app nothing of this applies: there the key sits in the Android Keystore.

## In plain words

- Records stay in the browser of the device. There is no account and no copy on a server.
- Everything is encrypted before it is written: records, settings, the PIN, the assistant key, partner secrets. The names
  of the entries are scrambled too, because "pain diary" already says something.
- Without a passphrase the app opens by itself, and so could someone who copies the browser's files.
- With a passphrase the records only open with it, or with Face ID or Touch ID beside it. Nobody can reset it.
- If the browser's data is deleted, the records are gone. Only a backup file brings them back.

## Protected against whom

| Who | PIN only | Passphrase |
|---|---|---|
| Someone who picks up the unlocked phone | The PIN page stops them. It is a door in the app, not encryption | Asked at every fresh start. While the app is open, only the PIN page stops them |
| Someone who copies the browser's files or finds an old device backup | **Not protected.** The browser's own key is in the same files | Protected, as well as the passphrase is good |
| Another website | Protected by the browser: each website has its own storage | The same |
| A browser extension that may read this website | **Not protected** while the app is open | **Not protected** while the app is open |
| Someone who controls our website, the GitHub account or the domain | **Not protected.** They could change the program and read what it opens | **Not protected** once the passphrase is typed |
| Software on the device that watches it | **Not protected** | **Not protected** |
| Someone who forces you to unlock | **Not protected** | **Not protected** |

An app from a store does not have the weakness about the website: its code cannot change without an update.

## How it works

- **Store.** One IndexedDB database, `cyclecare`, one row for each setting or list, each AES-256-GCM with its own nonce. The same
  format as on phones. A change is one step for the browser: the new value goes in and the one before it stays as a
  second copy, or nothing happens at all. "Saved" means the browser said it is on the disk (`durability: strict`).
- **Keys.** A random store key encrypts the records. A random root key encrypts the store key and all other secrets. The root
  key is only ever stored wrapped:
  - without a passphrase by an AES key the browser made and does not hand to scripts;
  - with a passphrase by a key from Argon2id (64 MiB, 2 passes);
  - with a passkey by the secret that only that passkey gives (WebAuthn PRF). It is an extra way in, never the only one.
- Every wrapped key and secret is stored twice, so one damaged row costs nothing.
- **Turning the passphrase on, or changing it, makes new keys** and encrypts everything again in one step. Browsers tidy up deleted data
  later, so an old key can lie in their files for a while. It does not open what is there now.
- **Earlier web builds** kept records readable in `localStorage`, and secrets there with their key beside them. The first start moves both,
  reads them back, compares, and only then deletes the old ones.
- **Damage.** A row that fails its check is replaced by the earlier copy, and "Your data" says so. If both are damaged, the recovery page
  opens what can be read and sets the rest aside. If the browser threw the whole database away, the app says that and does not pretend
  to be new. It knows from one word in `localStorage`, `cyclecare-kept`, which says nothing else.
- **One tab writes.** A second tab says so and can take over; the first one finishes and closes. Every change also checks inside the database
  that the tab still has its place, so a tab that was asleep cannot write old values back.
- **PIN.** Argon2id with the same cost as on phones. A PIN has at most a million values, so no hash protects it once the files are copied.
- **Erase everything** removes all rows and keys in one step, then the older leftovers, `localStorage`, `sessionStorage`, caches and databases of
  this website, looks whether they are gone and says what is not. Program files for offline use stay (`cyclecare-app-`). If it is cut short, the
  next start finishes it. The passkey no longer opens anything; its name can stay in the password manager until it is deleted there.
  One thing stays, encrypted, if partner data could not be deleted offline: the anonymous id needed to delete it later.

## Where records may be kept

| Where | What happens |
|---|---|
| iPhone, iPad: browser tab | No records. Safari deletes them after seven days without a visit, and the home screen app has separate storage. Only example records, in memory |
| iPhone, iPad: home screen | Yes |
| Mac: Safari tab | Asked first: the same seven days. The Dock or another browser is better |
| Mac: Dock, Chrome, Edge, Firefox; Windows, Linux | Yes |
| Android browser | Asked first: there is a real app |
| Private window, or a browser without the needed parts | Example records only, where the browser lets us notice |

Once there are records, the app asks the browser to keep them for good (`navigator.storage.persist()`) and shows the real answer in
"Your data". A yes means the browser does not clear them when space runs out. It does not stop a person from clearing them.
Backups are asked for from the first period or the third daily log on, on Today, every 14 days.

## Limits

- While the app is open, the keys are in its memory. The PIN page covers the app; it does not remove them.
- Two things stay readable in `localStorage` because the page needs them before the app starts: light or dark, and the server names of the
  person's own assistant or partner server, if any (`cc-web-look`, `cc-web-hosts`).
- The number of rows, their sizes and when they change can be seen in the files.
- Text that an earlier build wrote unencrypted was deleted, but the browser decides when its files forget it.
- Encrypted is not the same as kept. Deleting the icon or website data deletes everything, with no question from us.
- No screenshot blocking, and no control over the picture in the app switcher.
- A weak passphrase can be guessed by a computer that has the files. Three or four unrelated words are fine.

## What was tried

`.github/workflows/web-store.yml` runs all of this in Chromium and in WebKit, the engine of Safari, on Linux:

- 50 times the browser, or the page's process, was killed in the middle of writing: it always opened again, nothing was half
  written, and nothing that had been reported as saved was missing.
- Every storage of the site was searched for readable traces, after months of made-up records moved over from the unencrypted build.
- Single rows were changed, replaced and deleted; the disk was really full; a second tab took over; an erase was cut short.
- The passkey with a virtual authenticator in Chromium, with and without PRF, and with the passkey lost.
- Moving, locking, unlocking and erasing also in the real Safari on an iPhone simulator (iOS 26.5).

| Time in release mode | GitHub's Linux machine | iPhone simulator |
|---|---|---|
| Checking a PIN (19 MiB, 2 passes, as on phones) | 0.6 to 0.8 s | 0.8 s |
| Opening with the passphrase (64 MiB, 2 passes) | 2.1 to 3.1 s | 3.4 s |

Not tried: a real iPhone, Face ID with a real passkey there, the home screen app over several weeks, and what Safari answers to the request for
lasting storage once CycleCare is used often. In the tests it said no.
