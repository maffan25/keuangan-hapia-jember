(function (root) {
'use strict';
const V = typeof require !== 'undefined' ? require('./validasi.js') : root.KasValid;
const JENIS = { masuk: 'income', keluar: 'expense', awal: 'opening' };
function siapkan(raw, source) {
  const r = V.bersih({ events: raw.events || [], trx: raw.trx || [] });
  return {
    source,
    events: r.db.events.map(e => ({ legacy_id: e.id, name: e.nama, event_date: e.tgl, description: e.cat, budget: e.anggaran })),
    trx: r.db.trx.map(t => ({ legacy_id: t.id, trx_date: t.tgl, type: JENIS[t.jenis], amount: t.nominal, category: t.kat, description: t.ket, event_legacy: t.ev })),
    gagal: r.gagal
  };
}
async function kasUmum(SB) { const a = await SB.select('accounts', 'name=eq.' + encodeURIComponent('Kas umum') + '&select=id&limit=1'); if (!a.length) throw new Error('Kas "Kas umum" tidak ditemukan di server'); return a[0].id; }
const jalankan = (SB, p, akun) => SB.rpc('import_legacy', { p_source: p.source, p_account: akun, p_events: p.events, p_trx: p.trx, p_failed: p.gagal.length });
async function verifikasi(SB, p) {
  const f = 'legacy_source=eq.' + encodeURIComponent(p.source), tr = await SB.count('transactions', f), ev = await SB.count('events', f);
  return { ok: tr >= p.trx.length && ev >= p.events.length, serverTrx: tr, serverEv: ev };
}
const api = { siapkan, kasUmum, jalankan, verifikasi };
if (typeof module !== 'undefined') module.exports = api; else root.KasMig = api;
})(typeof window !== 'undefined' ? window : globalThis);
