# How partner sharing works

One person (the owner) shares chosen things with another (the partner), who gets their own dashboard. This page describes the design, what it protects, and what it does not.

To set up a server, see [SUPABASE_SETUP.md](../SUPABASE_SETUP.md).

## Pairing

1. The owner chooses what to share and taps **Create code**. The server returns eight characters, such as `K7QM-4XPD`. It works once, for 24 hours. A new code replaces an unused one.
2. The partner taps **I have a partner code** and enters it. O is read as 0; I and L as 1. The whole message can be pasted.
3. The phones exchange keys through the server.
4. The owner sees "Sam wants to connect" and taps **Approve** or **Not me**. Nothing is shared before that.

The code only finds the pairing. It is not a key: 40 bits could be searched by whoever holds the server.

| Limit | Value |
|---|---|
| Codes created | 10 an hour per person |
| Codes tried | 8 an hour per person, 60 an hour per network address |
| Open links per owner | 5 |
| Thoughts sent back | 5 a day per link |
| Life of a pairing | 90 days, renewed by every update |
| Life of a stored update | 35 days |

Wrong, used and expired codes get the same answer. Failed tries are counted even though they fail.

## Encryption

- Each phone makes an X25519 key pair for each link. Private keys stay in the phone's secure storage.
- The owner's phone first sends only a SHA-256 commitment to its key. The partner's phone sends its key after it has that commitment. Then the owner's key is revealed and checked.
- Both derive one key per direction with HKDF-SHA256.
- Each update is AES-256-GCM with a random nonce. The link, the kind of message and its number are bound to it, so it cannot be moved or replayed. Updates are padded, so their size does not show how much is shared.
- Both phones can show the same six-digit **safety number**.

The code is in `lib/features/partner/data/partner_crypto.dart`. The protocol has not been reviewed by an outside cryptographer. Do not advertise it as audited.

### What the server can see

- That two anonymous identities are linked, when, and when updates are sent.
- Whether sharing is paused, and that a thought was sent, not which one.
- The first name the partner typed, until the owner answers. Then it is deleted.
- Network addresses, as any server can. The attempt counter stores a keyed hash for two days.

It cannot read updates, thoughts or notes.

### What this does not protect against

- **A dishonest server, if nobody compares the safety number.** The server passes the keys along, so it could swap them. The number shows it, but comparing is optional.
- **The app's publisher.** Whoever ships the app could ship one that behaves differently.
- **Somebody with an unlocked phone**, or a copy of its secure storage. A link keeps the same keys for its whole life.
- **What the partner has already seen.** Stopping cannot take that back. An offline phone keeps its last update until it reconnects or the update expires.
- **One-off snapshots.** A `CC1-…` code is readable text with a typo check. It is not encrypted and cannot be withdrawn. The app says so when it makes one.

## What is shared

`PartnerShareSettings` is the only consent record. The preview, one-off codes and every live link are built from it by `buildPartnerSnapshot`, which reads only the fields that are switched on. The server cannot filter what it cannot read, so this happens on the owner's phone.

There is no switch for intimacy, protection, sex drive, pregnancy or ovulation tests, daily notes, the journal, temperature, weight or medication. They cannot be shared.

`estimatePolicyProvider` decides whether an estimate exists:

| Situation | Shared, if switched on |
|---|---|
| Pregnancy, or after a birth or loss | No cycle, period, fertility or history |
| Hormonal contraception | Cycle day and period range; no phase or fertile days |
| Predictions off | Cycle day and recorded periods |

When a pregnancy starts or ends, sharing pauses by itself and the owner is asked first. The partner sees "No update right now", as on any quiet day. First period mode does the same, and so does starting or stopping hormonal contraception for somebody who shares a fertility estimate.

A pause, a hold, a stop and an update that has run out look the same to the partner on every tab. Without a fertility estimate a message only says "Period", "Between periods" or "Before the period". Once the estimated range is over it says "No estimate right now", with no cycle day, as it does for cycles that vary too much. The rules are in `test/unit/partner/partner_privacy_test.dart`.

## The partner's dashboard

- It opens on Today / Calendar / Learn / Us, and asks nothing about a cycle.
- It works out each day's cycle day and phase from the shared dates and marks them as estimated. It stops the day before a period could start, or after a week if the period estimate is not shared.
- Feelings appear only on the day they were logged.
- It lists what is shared. It never says what is not.
- Reminders are scheduled on the partner's phone and do not mention a cycle.
- Pausing and stopping are never announced or explained.

## Staying up to date

The app syncs when it opens, when it returns to the front, half a second after a change, and every 45 seconds while it is open. While a pairing is waiting it checks every four seconds for up to ten minutes. There is no push and no background sync: if the owner does not open the app, the partner sees the last update.

Offline, "stop sharing" takes effect on the owner's phone at once and is sent to the server when it reconnects. Until then the last update stays readable on the server.

## Losing or erasing a phone

The anonymous identity lives only on that phone. A lost phone cannot stop its own links; the partner loses the last update after 35 days, and the link ends 90 days after the last update.

`erasePartnerData()` deletes the identity and its links on the server, then everything on the phone. If the server cannot be reached, the phone is wiped anyway and keeps only the anonymous identity, to finish the deletion later.

## Testing

```sh
npm ci --prefix test/backend/partner-db
node test/backend/partner-db/validate.mjs                    # SQL rules, under attack
flutter test test/integration/partner_end_to_end_test.dart   # two simulated phones, real SQL
```

To try it on two emulators, start the test server and follow what it prints:

```sh
node test/backend/partner-db/dev-server.mjs
```

It is for tests only: in memory, no TLS, localhost only. Debug builds accept plain http from `10.0.2.2` and `localhost`; release builds never do.

### Checks that need the real project

Not done yet. Record the results before announcing live sharing.

- Pair two phones on different networks. Compare the safety number.
- Enter a wrong code nine times: the ninth is refused. Check that another network is not affected, and that a made-up `X-Forwarded-For` header does not avoid the limit.
- Pause, and confirm the partner's dashboard empties within a minute.
- Stop in airplane mode, reconnect, and confirm the partner is disconnected.
- Erase on either phone, and confirm its row in `auth.users` is gone.
- Confirm `cc_private.cleanup()` runs.
