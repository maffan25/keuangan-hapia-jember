const test = require('node:test'), assert = require('node:assert'), V = require('../validasi.js');
test('tanggal', () => { assert(!V.tglOk('2026-13-45')); assert(!V.tglOk('2026-02-29')); assert(V.tglOk('2024-02-29')); assert(!V.tglOk('abc')); });
test('nominal', () => { for (const n of [0, -5, 1.5, 1e15, '5', NaN]) assert(!V.rupiahOk(n)); assert(V.rupiahOk(1)); assert(V.rupiahOk(9e12)); });
test('csv formula', () => { for (const s of ['=1+1', '+1', '-1', '@SUM(A1)', ' =x', '\tx']) assert(V.csvSel(s).startsWith('"\'')); assert.equal(V.csvSel('Iuran "A"'), '"Iuran ""A"""'); });
test('restore: tolak data jahat, id disterilkan', () => {
  const r = V.bersih({ events: [{ id: '"><img src=x onerror=alert(1)>', nama: 'X', tgl: '2026-01-01' }, { id: 5, nama: 'Ok', tgl: '2026-01-01', anggaran: 100 }],
    trx: [{ id: 1, jenis: 'masuk', tgl: '2026-01-02', kat: 'Iuran', nominal: 1000, ev: 999 }, { id: 1, jenis: 'keluar', tgl: '2026-01-03', kat: 'X', nominal: 500, ev: 5 },
      { id: 3, jenis: 'masuk', tgl: '2026-13-01', nominal: 1 }, { id: 4, jenis: 'keluar', tgl: '2026-01-01', nominal: -9 }, { id: 6, jenis: 'masuk', tgl: '2026-01-01', kat: 'Saldo awal', nominal: 700 }],
    set: { foto: 'javascript:alert(1)', logo: 'data:image/png;base64,AAAA', bg: 'evil', gelap: 999 } });
  assert.equal(r.db.events.length, 1); assert.equal(r.db.trx.length, 3); assert.equal(r.gagal.length, 3);
  assert.equal(new Set(r.db.trx.map(t => t.id)).size, 3); assert.equal(r.db.trx[0].ev, null); assert.equal(r.db.trx[1].ev, 5);
  assert.equal(r.db.trx[2].jenis, 'awal'); assert.equal(r.set.foto, null); assert(r.set.logo); assert.equal(r.set.bg, 'ethereal'); assert.equal(r.set.gelap, 85);
});
test('restore: format salah', () => { for (const x of [null, 5, {}, { trx: 'x' }]) assert.throws(() => V.bersih(x)); });
