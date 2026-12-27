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
| Fixed phrases sent back | 5 a day per link, counted on the partner's phone |
| Messages from the partner's side | 60 an hour per link, each at most 24,000 characters |
| Life of a pairing | 90 days, renewed by every update |
| Life of a stored update, and of a stored reply | 35 days |

Wrong, used and expired codes get the same answer. Failed tries are counted even though they fail.

## Encryption

- Each phone makes an X25519 key pair for each link. Private keys stay in the phone's secure storage.
- The owner's phone first sends only a SHA-256 commitment to its key. The partner's phone sends its key after it has that commitment. Then the owner's key is revealed and checked.
- Both derive one key per direction with HKDF-SHA256.
- Each update is AES-256-GCM with a random nonce. The link, the kind of message and its number are bound to it, so it cannot be moved or replayed. Updates are padded to steps of 1,024 bytes, and messages with a shared space to steps of 4,096, so their size does not show how much is in them. A fixed phrase on its own is not padded.
- Both phones can show the same six-digit **safety number**.

The code is in `lib/features/partner/data/partner_crypto.dart`. The protocol has not been reviewed by an outside cryptographer. Do not advertise it as audited.

### What the server can see

- That two anonymous identities are linked, when, and when updates are sent.
- Whether sharing is paused, and that a message was sent, not what is in it. From the larger padding it can tell that a link uses the shared space.
- The first name the partner typed, until the owner answers. Then it is deleted.
- Network addresses, as any server can. The attempt counter stores a keyed hash for two days.

It cannot read updates, phrases, answers, plans or requests.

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

## The shared space

Off by default on both phones, and separate for each link. It has a question for two, plans, and "Tonight I would like". Neither it nor sharing about the cycle switches the other on.

- **Each phone sends only what its owner wrote**, whole, inside the message it sends already: `us` in the update, `us` beside the phrase in the reply. What people see is worked out from both halves (`domain/shared_space.dart`), so two phones that changed things offline end up the same. What is left out of a half is gone from the other phone.
- **Answers** are a picture and, if both allow it, a line of 140 characters. The screens get a `SpaceView`, which says nothing about the other person's answer until this phone holds one to the same question. Skipping is not shown either. The answer is on the phone before that, so somebody who takes the app's storage apart could read it early. Do not write that it is locked.
- **The question** changes every four days by itself. Answers leave both phones after about ten days, when both apps have been open since.
- **Plans** are an idea and a day, without a place or a time. Either person can take one away, whoever added it.
- **Requests** go from the owner to the partner, from fixed pictures, for one calendar day. The replies are "On it" and "Not today, sorry".
- **Nothing says** when somebody answered, that they have not, or that they read something.

| Event | What happens to the space |
|---|---|
| The owner pauses, or sharing is held | It closes on both phones. The words stay where they are, unseen, until it resumes |
| Nothing about the cycle is shared | It goes on. The update then holds only its times and the space, and Today says "No update right now" |
| Either person turns it off | Everything both wrote goes from that phone at once and from the other when it hears of it |
| Stop, disconnect, erase, or a link that runs out | The same, before the link itself is removed |
| First period mode, or a birth year under 18 | It is not there |

A 3.1 app ignores `us`. The partner's app sends its half only after it has received one, because an older owner's app would show the phrase that goes along as new. After an update from 3.1 the newest message is opened once more, since its number was already used.

The space is kept in `cc.partner.space.v1`. It is in no backup, no one-off code and no preview, and the tracker never reads it.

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
