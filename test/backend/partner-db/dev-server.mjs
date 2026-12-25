// TEST ONLY. A stand-in for a hosted Supabase project, for trying partner
// sharing between two emulators or running the Dart end-to-end test.
//
//   node test/backend/partner-db/dev-server.mjs [port]     (default 54399)
//
// Everything lives in memory and is gone when it stops. It answers the four
// endpoints the app uses the way GoTrue and PostgREST do, including the empty
// 204 for void functions. It binds to 127.0.0.1; an Android emulator reaches it
// as http://10.0.2.2:<port>. It has no TLS and must never face a network.
import {createHmac, randomBytes, timingSafeEqual} from 'node:crypto';
import {createServer} from 'node:http';
import {pathToFileURL} from 'node:url';
import {addUser, createDatabase, rpc} from './database.mjs';

export const publicKey = 'dev-only-publishable-key';

const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');

export async function startServer({port = 0, tokenSeconds = 3600} = {}) {
  const db = await createDatabase();
  const secret = randomBytes(32);
  const refreshTokens = new Map();
  const sign = (text) => createHmac('sha256', secret).update(text).digest();

  function session(uid) {
    const now = Math.floor(Date.now() / 1000);
    const body = `${encode({alg: 'HS256', typ: 'JWT'})}.${encode({sub: uid, role: 'authenticated',
      aud: 'authenticated', is_anonymous: true, iat: now, exp: now + tokenSeconds})}`;
    const refresh = randomBytes(12).toString('base64url');
    refreshTokens.set(refresh, uid);
    return {access_token: `${body}.${sign(body).toString('base64url')}`, token_type: 'bearer',
      expires_in: tokenSeconds, expires_at: now + tokenSeconds, refresh_token: refresh,
      user: {id: uid, aud: 'authenticated', role: 'authenticated', is_anonymous: true}};
  }

  /** The caller's id, null without a token, or throws for a bad one. */
  function subject(header) {
    const token = /^Bearer (.+)$/.exec(header ?? '')?.[1];
    if (!token || token === publicKey) return null;
    const [head, body, signature] = token.split('.');
    const given = Buffer.from(signature ?? '', 'base64url');
    const expected = sign(`${head}.${body}`);
    if (given.length !== expected.length || !timingSafeEqual(given, expected)) throw new Error('JWSError');
    const claims = JSON.parse(Buffer.from(body, 'base64url').toString());
    if (claims.exp <= Date.now() / 1000) throw new Error('JWT expired');
    return claims.sub;
  }

  async function answer(request, body) {
    const url = new URL(request.url, 'http://localhost');
    if (request.method !== 'POST') return [405, {message: 'Only POST is supported here'}];
    if (request.headers.apikey !== publicKey) return [401, {message: 'No API key found in request'}];
    if (url.pathname === '/auth/v1/signup') return [200, session(await addUser(db))];
    if (url.pathname === '/auth/v1/token') {
      const uid = refreshTokens.get(body.refresh_token);
      const {rows} = await db.query('select 1 from auth.users where id = $1', [uid ?? null]);
      if (url.searchParams.get('grant_type') !== 'refresh_token' || !rows.length) {
        return [400, {code: 400, error_code: 'refresh_token_not_found', msg: 'Invalid Refresh Token: Refresh Token Not Found'}];
      }
      refreshTokens.delete(body.refresh_token);
      return [200, session(uid)];
    }
    const name = /^\/rest\/v1\/rpc\/([a-z_]+)$/.exec(url.pathname)?.[1];
    if (!name) return [404, {message: 'Not found'}];
    let uid;
    try {
      uid = subject(request.headers.authorization);
    } catch (error) {
      return [401, {code: 'PGRST301', message: error.message, details: null, hint: null}];
    }
    try {
      const headers = {'x-forwarded-for': request.socket.remoteAddress,
        ...(request.headers['x-forwarded-for'] && {'x-forwarded-for': request.headers['x-forwarded-for']})};
      const result = await rpc(db, {uid, headers}, name, body);
      return result.isVoid ? [204] : [200, result.value];
    } catch (error) {
      const status = error.code === 'PGRST202' ? 404
        : error.code === '42501' ? (uid ? 403 : 401)
        : error.code === '23503' ? 409 : 400;
      return [status, {code: error.code ?? 'XX000', message: error.message, details: null, hint: null}];
    }
  }

  const server = createServer(async (request, response) => {
    let text = '';
    for await (const chunk of request) {
      text += chunk;
      if (text.length > 100_000) { request.destroy(); return; }
    }
    let status, body;
    try {
      [status, body] = await answer(request, text ? JSON.parse(text) : {});
    } catch (error) {
      [status, body] = [400, {code: 'PGRST102', message: error.message}];
    }
    if (body === undefined) {
      response.writeHead(status).end();
    } else {
      response.writeHead(status, {'Content-Type': 'application/json; charset=utf-8'}).end(JSON.stringify(body));
    }
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(port, '127.0.0.1', resolve);
  });
  return {
    db,
    port: server.address().port,
    close: async () => {
      server.closeAllConnections();
      await new Promise((resolve) => server.close(resolve));
      await db.close();
    },
  };
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const {port} = await startServer({
    port: Number(process.argv[2] ?? 54399),
    tokenSeconds: Number(process.env.TOKEN_SECONDS ?? 3600),
  });
  // The first line is read by the Dart end-to-end test.
  console.log(`READY http://127.0.0.1:${port} ${publicKey}`);
  console.log(`
TEST ONLY. In memory, no TLS, localhost only.

Run the app on each emulator with:
  flutter run --debug --dart-define=PARTNER_URL=http://10.0.2.2:${port} --dart-define=PARTNER_KEY=${publicKey}
`);
}
