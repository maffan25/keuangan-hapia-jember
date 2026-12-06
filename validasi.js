(function (root) {
'use strict';
const BGS = ['ethereal', 'padang', 'senja', 'tengah', 'zamrud', 'foto'];
const IMG = /^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+\/=]+$/;
const MAKS = 9e12;
const tglOk = s => typeof s === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(s) && s >= '2000-01-01' && s <= '2100-12-31' && (d => !isNaN(d) && d.toISOString().slice(0, 10) === s)(new Date(s + 'T00:00:00Z'));
const rupiahOk = n => Number.isSafeInteger(n) && n > 0 && n <= MAKS;
const tt = (v, n) => String(v ?? '').replace(/[\u0000-\u001f]/g, ' ').slice(0, n);
const csvSel = s => { let v = String(s ?? ''); if (/^\s*[=+\-@]|^[\t\r]/.test(v)) v = "'" + v; return '"' + v.replace(/"/g, '""') + '"'; };
const idOk = n => Number.isSafeInteger(n) && n > 0;

function bersih(j) {
  const raw = Array.isArray(j) ? { trx: j, events: [] } : j;
  if (!raw || typeof raw !== 'object' || !Array.isArray(raw.trx)) throw new Error('Format cadangan tidak dikenal');
  const evIn = Array.isArray(raw.events) ? raw.events : [];
  if (raw.trx.length > 50000 || evIn.length > 5000) throw new Error('Data terlalu banyak');
  const gagal = [], evIds = new Set(), events = [], ids = new Set(), trx = [];
  evIn.forEach((x, i) => {
    const nama = tt(x && x.nama, 60).trim();
    if (!x || !idOk(x.id) || evIds.has(x.id) || !nama || !tglOk(x.tgl)) { gagal.push('Event #' + (i + 1)); return; }
    evIds.add(x.id);
    events.push({ id: x.id, nama, tgl: x.tgl, anggaran: Number.isSafeInteger(x.anggaran) && x.anggaran >= 0 && x.anggaran <= MAKS ? x.anggaran : 0, cat: tt(x.cat, 140) });
  });
  let seed = 0;
  raw.trx.forEach((t, i) => {
    const jenis = t && t.jenis === 'masuk' && t.kat === 'Saldo awal' ? 'awal' : t && t.jenis;
    if (!t || !['masuk', 'keluar', 'awal'].includes(jenis) || !tglOk(t.tgl) || !rupiahOk(t.nominal)) { gagal.push('Transaksi #' + (i + 1)); return; }
    let id = t.id;
    if (!idOk(id) || ids.has(id)) { do { id = Date.now() * 1000 + (seed++); } while (ids.has(id)); }
    ids.add(id);
    trx.push({ id, jenis, tgl: t.tgl, kat: tt(t.kat, 40).trim() || 'Lainnya', nominal: t.nominal, ket: tt(t.ket, 120), ev: idOk(t.ev) && evIds.has(t.ev) ? t.ev : null });
  });
  let set = null;
  if (raw.set && typeof raw.set === 'object') {
    const u = raw.set, ok = v => typeof v === 'string' && v.length <= 2e6 && IMG.test(v) ? v : null;
    set = { nama: tt(u.nama, 28), tagline: tt(u.tagline, 40), user: tt(u.user, 28), bg: BGS.includes(u.bg) ? u.bg : 'ethereal', gelap: Number.isFinite(u.gelap) ? Math.min(85, Math.max(0, Math.round(u.gelap))) : 35, logo: ok(u.logo), foto: ok(u.foto) };
  }
  return { db: { events, trx }, set, gagal };
}
const api = { BGS, IMG, MAKS, tglOk, rupiahOk, tt, csvSel, bersih };
if (typeof module !== 'undefined') module.exports = api; else root.KasValid = api;
})(typeof window !== 'undefined' ? window : globalThis);
