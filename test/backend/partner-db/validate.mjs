// Runs every partner migration in order on an in-memory PostgreSQL, then
// attacks the result. Prints one PASS line per property.
import {createHash, randomBytes} from 'node:crypto';
import assert from 'node:assert/strict';
import {addUser, asCaller, createDatabase, migrations, migrationSql, rpc} from './database.mjs';

const PREFIX = 'cc_partner_';
const b64 = (n) => randomBytes(n).toString('base64');
const commitment = () => createHash('sha256').update(randomBytes(48)).digest('hex');
const sealed = (n = 200) => b64(n);

const db = await createDatabase();
const [owner, partner, intruder] = [await addUser(db), await addUser(db), await addUser(db)];
let ip = 1;
/** A call from its own address, so IP limits only bite where they are tested. */
const call = async (uid, name, args, headers = {'x-forwarded-for': `10.0.${ip >> 8}.${ip++ & 255}`}) =>
  (await rpc(db, {uid, headers}, PREFIX + name, args)).value;
const refuses = (promise, pattern) => assert.rejects(promise, pattern && ((e) => pattern.test(e.message)));
const admin = (sql, params) => db.query(sql, params).then((r) => r.rows);
const linksOf = async (uid) => call(uid, 'links');
const linkOf = async (uid, id) => (await linksOf(uid)).find((l) => l.id === id);
const pass = (text) => console.log(`PASS ${text}`);

/** The whole handshake, up to the owner's answer. */
async function request(from, to, name = 'Sam') {
  const made = await call(from, 'create_code', {p_commitment: commitment()});
  assert.equal(made.status, 'ok');
  const taken = await call(to, 'redeem_code', {p_code: made.code, p_name: name});
  assert.equal(taken.status, 'ok');
  await call(to, 'offer_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)});
  await call(from, 'reveal_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)});
  return made;
}
async function pair(from, to) {
  const made = await request(from, to);
  assert.equal((await call(from, 'respond', {p_link_id: made.id, p_approve: true})).status, 'active');
  return made.id;
}

try {
  // ── Migrations ────────────────────────────────────────────────────────────
  assert.deepEqual(migrations, [...migrations].sort());
  assert.ok(!migrations.some((m) => m.startsWith('001')), '001 must never be deployable');
  const [base, ...later] = migrations.slice(migrations.findIndex((m) => m.startsWith('004')));
  // The CLI never reapplies a file, but a person might, and in this order.
  for (const name of [base, ...later]) await db.exec(migrationSql(name));
  await (await createDatabase({apply: [base]})).close();
  await (await createDatabase({apply: [base, ...later]})).close();
  pass(`${migrations.join(', ')} apply in order, twice; ${base} onwards needs nothing earlier`);

  const exposed = await admin(`select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')`);
  assert.deepEqual(exposed, []);
  assert.deepEqual(await admin(`select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and relkind = 'r'`), []);
  for (const old of ['create_invite', 'accept_invite', 'connections', 'revoke', 'disconnect']) {
    await refuses(call(owner, old, {}), /Unknown function/);
  }
  for (const uid of [null, owner]) {
    for (const sql of ['select * from cc_private.links', 'select * from cc_private.secret',
      'select * from cc_private.attempts', "select cc_private.code_hash('A')", 'select cc_private.cleanup()']) {
      await refuses(asCaller(db, {uid}, (tx) => tx.query(sql)), /permission denied/);
    }
  }
  for (const [name, args] of [['links', {}], ['create_code', {p_commitment: commitment()}],
    ['redeem_code', {p_code: 'AAAAAAAA'}], ['delete_me', {}], ['unlink', {p_link_id: owner}]]) {
    await refuses(call(null, name, args), /permission denied/);
  }
  pass('no public tables, no 2.4 functions, nothing callable without a session');

  // ── Codes ─────────────────────────────────────────────────────────────────
  const first = await call(owner, 'create_code', {p_commitment: commitment()});
  assert.match(first.code, /^[0-9A-HJKMNP-TV-Z]{4}-[0-9A-HJKMNP-TV-Z]{4}$/);
  const life = new Date(first.expires_at) - Date.now();
  assert.ok(life > 23.9 * 3600e3 && life <= 24 * 3600e3 + 5000);
  const [stored] = await admin('select code_hash from cc_private.links where id = $1', [first.id]);
  const plain = first.code.replace('-', '');
  assert.notEqual(stored.code_hash, createHash('sha256').update(plain).digest('hex'));
  assert.ok(!JSON.stringify(await admin('select * from cc_private.links')).includes(plain));
  pass('code is 8 unambiguous characters for 24 hours and only a peppered hash is kept');

  assert.deepEqual(await call(owner, 'redeem_code', {p_code: first.code}), {status: 'own_code'});
  const second = await call(owner, 'create_code', {p_commitment: commitment()});
  assert.deepEqual(await call(partner, 'redeem_code', {p_code: first.code}), {status: 'invalid'});
  pass('own code is refused and a new code replaces the old one');

  await admin("update cc_private.links set code_expires_at = now() - interval '1 second' where id = $1", [second.id]);
  assert.deepEqual(await call(partner, 'redeem_code', {p_code: second.code}), {status: 'invalid'});
  assert.equal((await linkOf(owner, second.id)).state, 'ended');
  pass('an expired code gives the same answer as a wrong one');

  await refuses(call(owner, 'create_code', {p_commitment: 'nope'}), /commitment/);

  // ── Handshake and approval ────────────────────────────────────────────────
  const made = await call(owner, 'create_code', {p_commitment: commitment()});
  // Typed the way people type: lower case, O for 0, I or L for 1, spaces.
  const messy = ` ${made.code.toLowerCase().replaceAll('0', 'o').replaceAll('1', 'l').replace('-', ' - ')} `;
  const taken = await call(partner, 'redeem_code', {p_code: messy, p_name: '  Sam\u0007 ' + 'x'.repeat(80)});
  assert.equal(taken.status, 'ok');
  assert.match(taken.commitment, /^[0-9a-f]{64}$/);
  assert.deepEqual(await call(intruder, 'redeem_code', {p_code: made.code}), {status: 'invalid'});
  const waiting = await linkOf(partner, made.id);
  assert.deepEqual(Object.keys(waiting).sort(), ['expires_at', 'id', 'owner_key', 'owner_nonce', 'role', 'state']);
  assert.ok(!JSON.stringify([waiting, await linkOf(owner, made.id)]).match(new RegExp(`${owner}|${partner}`)));
  pass('codes are single use, forgiving to type, and no user id is ever returned');

  await refuses(call(owner, 'respond', {p_link_id: made.id, p_approve: true}), /not exchanged keys/);
  await refuses(call(owner, 'reveal_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)}), /no longer open/);
  await refuses(call(intruder, 'offer_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)}), /no longer open/);
  await refuses(call(partner, 'offer_key', {p_link_id: made.id, p_key: b64(31), p_nonce: b64(16)}), /Invalid key/);
  await refuses(call(partner, 'offer_key', {p_link_id: made.id, p_key: 'A===', p_nonce: b64(16)}), /Invalid key/);
  const partnerKey = b64(32);
  await call(partner, 'offer_key', {p_link_id: made.id, p_key: partnerKey, p_nonce: b64(16)});
  await refuses(call(partner, 'offer_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)}), /no longer open/);
  const ownerKey = b64(32);
  await call(owner, 'reveal_key', {p_link_id: made.id, p_key: ownerKey, p_nonce: b64(16)});
  await refuses(call(owner, 'reveal_key', {p_link_id: made.id, p_key: b64(32), p_nonce: b64(16)}), /no longer open/);
  const asked = await linkOf(owner, made.id);
  assert.equal(asked.state, 'requested');
  assert.equal(asked.partner_name.length, 40);
  assert.ok(asked.partner_name.startsWith('Sam'));
  assert.equal(asked.partner_key, partnerKey);
  assert.equal((await linkOf(partner, made.id)).owner_key, ownerKey);
  pass('keys are exchanged once, in commitment order, and cannot be replaced');

  assert.equal((await call(owner, 'publish', {p_link_id: made.id, p_revision: 1, p_ciphertext: sealed()})).status, 'ended');
  for (const p_approve of [true, false]) {
    await refuses(call(partner, 'respond', {p_link_id: made.id, p_approve}), /no request/);
    await refuses(call(intruder, 'respond', {p_link_id: made.id, p_approve}), /no request/);
  }
  assert.equal((await call(owner, 'respond', {p_link_id: made.id, p_approve: true})).status, 'active');
  await refuses(call(owner, 'respond', {p_link_id: made.id, p_approve: true}), /no request/);
  assert.equal((await linkOf(owner, made.id)).partner_name, null);
  assert.equal((await admin('select partner_name from cc_private.links where id = $1', [made.id]))[0].partner_name, null);
  pass('only the owner can approve; nothing can be sent before; the name is then forgotten');

  const declined = await request(owner, intruder);
  assert.equal((await call(owner, 'respond', {p_link_id: declined.id, p_approve: false})).status, 'ended');
  const after = await linkOf(intruder, declined.id);
  assert.equal(after.state, 'ended');
  assert.equal(after.owner_key, null);
  pass('a declined request leaves the other person with nothing');

  // ── Snapshots ─────────────────────────────────────────────────────────────
  const id = made.id;
  const one = sealed();
  assert.equal((await call(owner, 'publish', {p_link_id: id, p_revision: 5, p_ciphertext: one})).status, 'ok');
  let seen = await linkOf(partner, id);
  assert.equal(seen.ciphertext, one);
  assert.equal(seen.revision, 5);
  for (const p_revision of [5, 4, 0]) {
    assert.equal((await call(owner, 'publish', {p_link_id: id, p_revision, p_ciphertext: sealed()})).status, 'stale');
  }
  for (const uid of [partner, intruder]) {
    assert.equal((await call(uid, 'publish', {p_link_id: id, p_revision: 99, p_ciphertext: sealed()})).status, 'ended');
    assert.equal((await call(uid, 'pause', {p_link_id: id})).status, 'ended');
    assert.equal((await call(uid, 'allow_reactions', {p_link_id: id, p_allowed: false})).status, 'ended');
  }
  await refuses(call(owner, 'publish', {p_link_id: id, p_revision: 6, p_ciphertext: '{"ph":"luteal"}'}), /Invalid/);
  await refuses(call(owner, 'publish', {p_link_id: id, p_revision: 6, p_ciphertext: 'A'.repeat(24001)}), /Invalid/);
  assert.equal((await linkOf(partner, id)).ciphertext, one);
  assert.equal(await linkOf(intruder, id), undefined);
  pass('only the owner publishes, readable text is refused, and revisions never go back');

  assert.equal((await call(owner, 'pause', {p_link_id: id})).status, 'paused');
  seen = await linkOf(partner, id);
  assert.equal(seen.ciphertext, null);
  assert.equal('paused' in seen, false);
  assert.equal((await admin('select ciphertext from cc_private.links where id = $1', [id]))[0].ciphertext, null);
  assert.equal((await call(owner, 'publish', {p_link_id: id, p_revision: 6, p_ciphertext: sealed()})).status, 'stale');
  assert.equal((await linkOf(owner, id)).paused, true);
  assert.equal((await call(owner, 'publish', {p_link_id: id, p_revision: 7, p_ciphertext: sealed()})).status, 'ok');
  assert.equal((await linkOf(owner, id)).paused, false);
  pass('pause deletes the stored snapshot, is not announced, and beats an upload already in flight');

  // ── Reactions ─────────────────────────────────────────────────────────────
  const thought = sealed(60);
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 10, p_ciphertext: thought})).status, 'ok');
  assert.equal((await linkOf(owner, id)).reaction, thought);
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 10, p_ciphertext: thought})).status, 'stale');
  assert.equal((await call(owner, 'react', {p_link_id: id, p_seq: 11, p_ciphertext: thought})).status, 'ended');
  assert.equal((await call(intruder, 'react', {p_link_id: id, p_seq: 11, p_ciphertext: thought})).status, 'ended');
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 3, p_ciphertext: thought})).seq, 10);
  // As large as an update, and no larger; never readable text.
  const large = 'A'.repeat(24000);
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 11, p_ciphertext: large})).status, 'ok');
  assert.equal((await linkOf(owner, id)).reaction, large);
  await refuses(call(partner, 'react', {p_link_id: id, p_seq: 12, p_ciphertext: large + 'AAAA'}), /Invalid message/);
  await refuses(call(partner, 'react', {p_link_id: id, p_seq: 12, p_ciphertext: '{"us":{"nt":"See you at six tonight, love"}}'}), /Invalid message/);
  await refuses(call(partner, 'react', {p_link_id: id, p_seq: 12, p_ciphertext: null}), /Invalid message/);
  assert.equal('reaction' in (await linkOf(partner, id)), false, 'the partner is not sent its own reply back');
  // A pause withdraws the owner's update and leaves the partner's reply.
  await call(owner, 'pause', {p_link_id: id});
  assert.equal((await linkOf(partner, id)).ciphertext, null);
  assert.equal((await linkOf(owner, id)).reaction, large);
  // Read again after a week away; gone after 35 days.
  await admin("update cc_private.links set reaction_at = now() - interval '34 days' where id = $1", [id]);
  await admin('select cc_private.cleanup()');
  assert.equal((await linkOf(owner, id)).reaction, large);
  await admin("update cc_private.links set reaction_at = now() - interval '36 days' where id = $1", [id]);
  await admin('select cc_private.cleanup()');
  assert.equal((await linkOf(owner, id)).reaction, null);
  assert.equal((await linkOf(owner, id)).state, 'active');
  // 2 of 60 used in this hour. The window is a clock hour, so start it afresh.
  await admin("delete from cc_private.attempts where bucket = 'reply:' || $1", [id]);
  for (let i = 0; i < 60; i++) {
    assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 20 + i, p_ciphertext: thought})).status, 'ok');
  }
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 90, p_ciphertext: thought})).status, 'rate_limited');
  await call(owner, 'allow_reactions', {p_link_id: id, p_allowed: false});
  assert.equal((await linkOf(owner, id)).reaction, null);
  assert.equal((await call(partner, 'react', {p_link_id: id, p_seq: 91, p_ciphertext: thought})).status, 'off');
  pass('replies are partner only, bounded, kept 35 days, limited to 60 an hour, and the owner can turn them off');

  // ── Time ──────────────────────────────────────────────────────────────────
  await admin("update cc_private.links set expires_at = now() + interval '3 days' where id = $1", [id]);
  await call(owner, 'publish', {p_link_id: id, p_revision: 9, p_ciphertext: sealed()});
  assert.ok(new Date((await linkOf(owner, id)).expires_at) - Date.now() > 89 * 864e5);
  await admin("update cc_private.links set snapshot_expires_at = now() - interval '1 second' where id = $1", [id]);
  assert.equal((await linkOf(partner, id)).ciphertext, null);
  await admin("update cc_private.links set expires_at = now() - interval '1 second' where id = $1", [id]);
  assert.equal((await linkOf(partner, id)).state, 'ended');
  assert.equal((await call(owner, 'publish', {p_link_id: id, p_revision: 10, p_ciphertext: sealed()})).status, 'ended');
  await admin('select cc_private.cleanup()');
  assert.equal(await linkOf(owner, id), undefined);
  pass('publishing renews a pairing; an expired snapshot or pairing cannot be read and is removed');

  // ── Unlink and erase ──────────────────────────────────────────────────────
  for (const by of [owner, partner]) {
    const link = await pair(owner, partner);
    await call(owner, 'publish', {p_link_id: link, p_revision: 1, p_ciphertext: sealed()});
    await call(partner, 'react', {p_link_id: link, p_seq: 1, p_ciphertext: sealed()});
    await call(intruder, 'unlink', {p_link_id: link});
    assert.equal((await linkOf(partner, link)).state, 'active');
    for (let i = 0; i < 2; i++) assert.equal((await call(by, 'unlink', {p_link_id: link})).status, 'ended');
    const [row] = await admin('select * from cc_private.links where id = $1', [link]);
    for (const column of ['ciphertext', 'owner_key', 'owner_nonce', 'partner_key', 'partner_nonce', 'reaction_ciphertext']) {
      assert.equal(row[column], null, column);
    }
    assert.equal((await linkOf(partner, link)).state, 'ended');
    assert.equal((await call(partner, 'react', {p_link_id: link, p_seq: 2, p_ciphertext: sealed()})).status, 'ended');
  }
  assert.equal((await call(owner, 'unlink', {p_link_id: intruder})).status, 'ended');
  pass('either side can end it, twice if a reply is lost; keys and data go at once');

  const oneWay = await pair(owner, partner);
  const otherWay = await pair(partner, owner);
  assert.deepEqual((await linksOf(owner)).filter((l) => l.state === 'active').map((l) => l.role).sort(), ['owner', 'partner']);
  const again = await pair(owner, partner);
  assert.equal((await linkOf(owner, oneWay)).state, 'ended');
  assert.equal((await linkOf(owner, otherWay)).state, 'active');
  pass('two people can share both ways, and pairing again replaces only the same direction');

  assert.equal((await call(owner, 'delete_me')).status, 'deleted');
  assert.equal((await admin('select count(*)::int as n from auth.users where id = $1', [owner]))[0].n, 0);
  assert.equal(await linkOf(partner, again), undefined);
  assert.equal((await admin('select count(*)::int as n from cc_private.links where $1 in (owner_id, partner_id)', [owner]))[0].n, 0);
  const named = await addUser(db, {anonymous: false});
  await call(named, 'delete_me');
  assert.equal((await admin('select count(*)::int as n from auth.users where id = $1', [named]))[0].n, 1);
  pass('erasing removes every link and the anonymous identity, never a named account');

  // ── A stranger who learned a link id ──────────────────────────────────────
  {
    const [o, p, x] = [await addUser(db), await addUser(db), await addUser(db)];
    const pending = await request(o, p);
    // Before approval the owner cannot publish and the requester sees nothing.
    assert.equal((await call(o, 'publish', {p_link_id: pending.id, p_revision: 1, p_ciphertext: sealed()})).status, 'ended');
    const asked = await linkOf(p, pending.id);
    assert.equal(asked.ciphertext, undefined);
    assert.equal(asked.revision, undefined);
    assert.equal((await call(p, 'react', {p_link_id: pending.id, p_seq: 1, p_ciphertext: sealed(60)})).status, 'ended');
    // A stranger cannot approve, take over, read or change it.
    await refuses(call(x, 'respond', {p_link_id: pending.id, p_approve: true}));
    await refuses(call(x, 'offer_key', {p_link_id: pending.id, p_key: b64(32), p_nonce: b64(16)}));
    await refuses(call(x, 'reveal_key', {p_link_id: pending.id, p_key: b64(32), p_nonce: b64(16)}));
    await refuses(call(p, 'respond', {p_link_id: pending.id, p_approve: true}));
    assert.equal((await call(o, 'respond', {p_link_id: pending.id, p_approve: true})).status, 'active');
    await call(o, 'publish', {p_link_id: pending.id, p_revision: 1, p_ciphertext: sealed()});
    assert.equal((await call(x, 'publish', {p_link_id: pending.id, p_revision: 10, p_ciphertext: sealed()})).status, 'ended');
    assert.equal((await call(x, 'pause', {p_link_id: pending.id})).status, 'ended');
    assert.equal((await call(x, 'allow_reactions', {p_link_id: pending.id, p_allowed: false})).status, 'ended');
    assert.equal((await call(x, 'react', {p_link_id: pending.id, p_seq: 5, p_ciphertext: sealed(60)})).status, 'ended');
    assert.equal((await call(p, 'publish', {p_link_id: pending.id, p_revision: 10, p_ciphertext: sealed()})).status, 'ended');
    assert.equal((await call(p, 'pause', {p_link_id: pending.id})).status, 'ended');
    assert.equal(await linkOf(x, pending.id), undefined);
    const seen = await linkOf(p, pending.id);
    assert.equal(seen.revision, 1);
    assert.equal(seen.partner_key, undefined, 'the partner is never sent its own or other keys back');
    assert.equal(JSON.stringify(seen).includes(o), false, 'no user id');
    // The stranger cannot redeem a used code either, and gets the usual answer.
    const fresh = await call(o, 'create_code', {p_commitment: commitment()});
    await call(p, 'redeem_code', {p_code: fresh.code});
    assert.equal((await call(x, 'redeem_code', {p_code: fresh.code})).status, 'invalid');
    await refuses(call(x, 'offer_key', {p_link_id: fresh.id, p_key: b64(32), p_nonce: b64(16)}));
  }
  pass('a stranger holding a link id can neither read, approve, join, publish, pause nor react');

  // ── Guessing ──────────────────────────────────────────────────────────────
  const target = await addUser(db);
  const live = await call(target, 'create_code', {p_commitment: commitment()});
  const guesser = await addUser(db);
  for (let i = 0; i < 8; i++) {
    assert.equal((await call(guesser, 'redeem_code', {p_code: 'ZZZZ-ZZZ' + i})).status, 'invalid');
  }
  // The right code, one try too late.
  assert.equal((await call(guesser, 'redeem_code', {p_code: live.code})).status, 'rate_limited');
  assert.equal((await linkOf(target, live.id)).state, 'invited');
  const headers = {'cf-connecting-ip': '203.0.113.9', 'x-forwarded-for': 'spoofed'};
  let limited = 0;
  for (let i = 0; i < 70; i++) {
    const fresh = await addUser(db);
    headers['x-forwarded-for'] = `198.51.100.${i}`;
    if ((await call(fresh, 'redeem_code', {p_code: 'ZZZZZZZZ'}, headers)).status === 'rate_limited') limited++;
  }
  assert.equal(limited, 10);
  for (let i = 0; i < 9; i++) await call(target, 'create_code', {p_commitment: commitment()});
  assert.equal((await call(target, 'create_code', {p_commitment: commitment()})).status, 'rate_limited');
  pass('failed guesses are counted: 8 an hour per person, 60 per address, new identities included');

  const busy = await addUser(db);
  for (let i = 0; i < 5; i++) await pair(busy, await addUser(db));
  assert.equal((await call(busy, 'create_code', {p_commitment: commitment()})).status, 'too_many');
  pass('one person can hold at most five links');

  console.log('ALL PARTNER DATABASE CHECKS PASSED');
} catch (error) {
  console.error('VALIDATION FAILED:', error);
  process.exitCode = 1;
} finally {
  await db.close();
}
