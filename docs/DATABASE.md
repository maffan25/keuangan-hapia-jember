# Skema database Kas HAPIA 4.0 (Supabase / PostgreSQL)

Status: **ditulis, belum diuji pada database nyata.** Uji di proyek staging sebelum dipakai.

## Menjalankan
1. Buat proyek Supabase. Buka SQL Editor, tempel isi `supabase/migrations/20261206000000_init.sql`, jalankan.
2. Authentication > Users > tambahkan akun pertama (email + kata sandi).
3. Jadikan akun itu admin (sekali saja, di SQL Editor):
   `update public.profiles set role_code='admin', active=true where id = (select id from auth.users where email='EMAIL-ANDA');`
4. Akun baru otomatis berstatus **nonaktif, role pengurus** sampai admin mengaktifkan dan menetapkan role.

## Tabel
profiles, roles, organization_settings, accounts (multi-kas), events, financial_periods, transactions, transfers (perpindahan internal, bukan pemasukan/pengeluaran), approvals, transaction_attachments, audit_logs (append-only), legacy_import_log (laporan migrasi).

## Aturan yang ditegakkan di database
- Nominal `numeric(18,2)`, wajib > 0 dan ≤ Rp 9 triliun; tanggal harus valid (2000–2100).
- Transaksi tidak bisa dihapus; pembatalan lewat `cancel_transaction` (Ketua, Bendahara, Admin; alasan opsional). Yang dibatalkan tidak dapat diubah lagi.
- Pengeluaran di atas `organization_settings.approval_threshold` otomatis berstatus *pending* dan hanya disetujui/ditolak lewat `decide_transaction` (Ketua/Admin). Batas NULL = belum ada batas.
- Mengubah nominal/jenis/kas/tanggal transaksi yang sudah diproses mengevaluasi ulang persetujuan.
- Periode tertutup (`close_period`, per semester) menolak tambah/ubah/batal transaksi dan transfer di rentangnya. Penutupan ditolak bila masih ada draft/pending.
- Semua perubahan tabel utama tercatat di `audit_logs` (nilai sebelum/sesudah, pelaku); tabel ini tidak dapat diubah/dihapus lewat API.
- Saldo: `account_balances` = saldo awal + pemasukan − pengeluaran + transfer masuk − transfer keluar (hanya transaksi *approved*).
- Hak akses: admin semua; ketua lihat semua + setujui + batalkan; bendahara catat/ubah/batalkan; pengurus hanya lihat transaksi *approved*; auditor baca saja + audit log.

## Keputusan yang masih terbuka (asumsi sementara)
- Nominal batas persetujuan Ketua (atur lewat `organization_settings`).
- Apakah pembuat transaksi boleh menyetujui transaksinya sendiri (saat ini boleh, hanya Admin yang berperan ganda).
- Prosedur koreksi periode tertutup (belum ada `reopen_period`).
- Daftar kas awal (saat ini hanya "Kas umum").
- Kebijakan penghapusan file bukti (saat ini tidak ada yang bisa menghapus).

## Menghubungkan aplikasi dan memindahkan data lama
1. Jalankan kedua file di `supabase/migrations/` (urut nama file).
2. Isi `config.js` dengan URL proyek dan anon key (bukan service_role).
3. Buka Laporan > Server (Supabase) > Masuk. Pastikan akun sudah diaktifkan admin dengan peran admin atau bendahara.
4. Tekan "Pindahkan data lokal ke server". Cadangan JSON terunduh otomatis; semua data masuk dalam satu transaksi database (gagal = tidak ada yang berubah); menjalankan ulang tidak menggandakan data; data lokal tidak dihapus.
5. Periksa laporan hasil (dipindahkan / sudah ada / tidak valid / jumlah di server) sebelum membersihkan data lokal.
Catatan: data lama masuk ke "Kas umum" dan berstatus disetujui. Lakukan migrasi sebelum menutup periode.
