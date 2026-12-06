# Kas HAPIA

Web manajemen arus keuangan dan kas Himpunan Alumni Pesantren Islam Al Irsyad (HAPIA).
Situs statis (HTML, CSS, JS) tanpa proses build. Tampilan dashboard gelap bergaya kaca (tema Ethereal bawaan); nama, logo, dan latar belakang dapat diubah lewat ikon pengaturan. Animasi klik, latar aurora bergerak, dan cetak laporan A4 profesional. Fitur: ringkasan keseluruhan, pengelompokan per event (pemasukan, pengeluaran, grafik, ringkasan), laporan bulanan, ekspor CSV dan cadangan.

## Deploy
1. Unggah semua isi folder ini ke repositori GitHub.
2. Di Vercel: Add New > Project > pilih repositori. Framework Preset: Other. Build Command dan Output Directory dikosongkan.
3. Deploy.

## Versi 3.4
- Restore cadangan divalidasi ketat (tanggal, nominal bulat positif, ID, event, pengaturan); data lama tidak berubah bila gagal.
- Ekspor CSV dilindungi dari formula injection.
- "Saldo awal" kini jenis transaksi tersendiri, tidak lagi dihitung sebagai pemasukan.
- Header keamanan (CSP, X-Frame-Options) di vercel.json; logo diperkecil.
- Tes: `node --test tests/validasi.test.js`

## Catatan data
Data tersimpan di localStorage peramban perangkat yang dipakai. Gunakan menu Laporan > Unduh cadangan secara berkala.
