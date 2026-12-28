// Presses the store probe from inside the page, for a browser nobody can
// drive from outside: the real Safari on an iPhone simulator. It goes on
// where it was after each reload.
(async () => {
  const out = JSON.parse(sessionStorage.getItem('check') || '{"step":0}');
  const end = async () => fetch('result', { method: 'POST', body: JSON.stringify(out) });
  const again = () => { out.step++; sessionStorage.setItem('check', JSON.stringify(out)); location.reload(); };
  const ask = async (what, args = {}) => {
    const answer = JSON.parse(await window.cc(what, JSON.stringify(args)));
    if (answer.error) throw new Error(`${what}: ${answer.error}`);
    return answer.ok;
  };
  const rows = () => new Promise((ok) => {
    const r = indexedDB.open('cyclecare');
    r.onsuccess = () => {
      const s = r.result.transaction('rows').objectStore('rows').getAll();
      s.onsuccess = () => { r.result.close(); ok(s.result); };
    };
  });
  try {
    for (let i = 0; !window.cc; i++) {
      if (i > 900) throw new Error('the probe did not start');
      await new Promise((r) => setTimeout(r, 200));
    }
    if (out.step === 0) {
      out.agent = navigator.userAgent;
      try { out.capabilities = await PublicKeyCredential.getClientCapabilities(); } catch (e) { out.capabilities = String(e); }
      out.place = await ask('place');
      out.gate = await ask('start', { pastGate: false });
      out.passkeyOffered = await ask('passkeyAvailable');
      localStorage.setItem('flutter.old', JSON.stringify('cramps at night'));
      out.start = await ask('start');
      out.moved = await ask('get', { key: 'old' }) === 'cramps at night' && localStorage.getItem('flutter.old') === null;
      out.set = await ask('set', { key: 'a', value: 'cramps '.repeat(20000) });
      const all = await rows();
      out.keysReadable = all.filter((v) => v instanceof CryptoKey).map((k) => k.extractable);
      out.recordsReadable = all.some((v) => v instanceof Uint8Array && new TextDecoder('latin1').decode(v).includes('cramps'));
      out.promise = await ask('askPromise');
      again();
    } else if (out.step === 1) {
      out.second = [await ask('start'), (await ask('get', { key: 'a' })).length];
      await ask('protect', { value: 'purple tram sings' });
      again();
    } else {
      out.locked = [await ask('start'), await ask('phrase', { value: 'wrong words' }), await ask('phrase', { value: 'purple tram sings' }), (await ask('get', { key: 'a' })).length];
      out.speed = await ask('hashPin');
      out.erased = await ask('erase');
      out.after = [await ask('start'), Object.keys(await ask('all')).length];
      out.done = true;
      await end();
    }
  } catch (e) { out.error = String(e); await end(); }
})();
