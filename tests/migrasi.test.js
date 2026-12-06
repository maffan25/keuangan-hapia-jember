const test = require('node:test'), assert = require('node:assert');
const store = {}; globalThis.localStorage = { getItem: k => store[k] ?? null, setItem: (k, v) => store[k] = String(v), removeItem: k => delete store[k] };
globalThis.KAS_CONFIG = { url: 'https://abc.supabase.co', anonKey: 'x'.repeat(40) };
const calls = []; globalThis.fetch = async (u, o) => { calls.push([u, o]);
  if (u.includes('/auth/v1/token')) return { ok: true, json: async () => ({ access_token: 'AT', refresh_token: 'RT', expires_in: 3600, user: { id: 'u1', email: 'a@b.c' } }) };
  if (u.includes('/rpc/')) return { ok: true, text: async () => '{"trx_imported":2}' };
  if (u.includes('select=id')) return { ok: true, headers: { get: () => '0-0/7' } };
  return { ok: false, json: async () => ({ message: 'ditolak' }), status: 403 }; };
const SB = require('../supa.js'), M = require('../migrasi.js');
test('siapkan: pemetaan jenis, validasi, relasi event', () => {
  const p = M.siapkan({ events: [{ id: 10, nama: 'Halal Bihalal', tgl: '2026-04-01', anggaran: 500000, cat: 'Aula' }],
    trx: [{ id: 1, jenis: 'masuk', tgl: '2026-04-02', kat: 'Iuran', nominal: 1000, ket: 'a', ev: 10 }, { id: 2, jenis: 'masuk', tgl: '2026-01-01', kat: 'Saldo awal', nominal: 5000, ket: '', ev: null },
      { id: 3, jenis: 'keluar', tgl: '2026-04-03', kat: 'Konsumsi', nominal: -1, ket: '', ev: 10 }] }, 'src-12345678');
  assert.deepEqual(p.trx.map(t => t.type), ['income', 'opening']); assert.equal(p.trx[0].event_legacy, 10); assert.equal(p.events[0].budget, 500000); assert.equal(p.gagal.length, 1);
});
test('klien: login, rpc membawa token, count, galat dibaca', async () => {
  assert(SB.aktif); assert.equal((await SB.signIn('a@b.c', 'pw')).email, 'a@b.c');
  const r = await SB.rpc('import_legacy', { p_source: 's' }); assert.equal(r.trx_imported, 2);
  assert.equal(calls.at(-1)[1].headers.Authorization, 'Bearer AT');
  assert.equal(await SB.count('transactions', 'x=eq.1'), 7);
  await assert.rejects(() => SB.select('profiles', 'a=1'), /ditolak/);
  await SB.signOut(); assert.equal(SB.user(), null); await assert.rejects(() => SB.rpc('x'), /Belum masuk/);
});
