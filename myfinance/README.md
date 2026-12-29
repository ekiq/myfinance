# MyFinance

Aplikasi pencatatan keuangan pribadi berbasis React + Vite + Supabase.

## 1. Konfigurasi
1. Salin `.env.example` menjadi `.env` (atau `.env.local`).
2. Isi `VITE_SUPABASE_URL` dengan `https://qqpnekhxgyhbuumomdfl.supabase.co`.
3. Isi `VITE_SUPABASE_PUBLISHABLE_KEY` dengan publishable key dari Supabase.
4. Jangan pernah memasukkan Secret Key / service_role key ke frontend.

## 2. Jalankan di komputer
Pastikan Node.js versi 18 atau lebih baru terpasang.
```bash
npm install
npm run dev
```
Buka alamat lokal yang ditampilkan Vite, biasanya http://localhost:5173.

Untuk mengecek build produksi:
```bash
npm run build
npm run preview
```

## 3. Supabase
Project URL sudah disetel pada `.env.example`. Aplikasi memakai tabel `public.transactions` dan `public.savings_goals` yang telah dibuat melalui SQL sebelumnya, termasuk RLS policies.

Pastikan Supabase Authentication > Providers > Email aktif. Untuk pengujian, daftar akun melalui aplikasi. Jika konfirmasi email diaktifkan, verifikasi email sebelum login.

## 4. Deploy ke Vercel
1. Upload folder project ini ke repository GitHub.
2. Import repository di Vercel.
3. Tambahkan environment variables:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_PUBLISHABLE_KEY`
4. Deploy. Untuk aplikasi Vite, Vercel akan mendeteksi build command `npm run build` dan output directory `dist`.

## Fitur
- Registrasi dan login email/password.
- Dashboard saldo, pemasukan, pengeluaran, saving rate.
- CRUD transaksi pemasukan/pengeluaran.
- Kategori dan sumber pemasukan.
- Target tabungan.
- Grafik arus kas dan komposisi pengeluaran.
- Export transaksi CSV.


## 5. Multi Rekening & Transfer
1. Buka Supabase Dashboard > SQL Editor.
2. Jalankan seluruh isi `supabase/multi_account.sql` satu kali.
3. Jalankan `npm run build` untuk memastikan aplikasi dapat dibangun.
4. Commit dan push perubahan ke GitHub. Vercel akan melakukan deployment otomatis.
5. Login ke MyFinance, buka menu **Rekening**, lalu tambahkan rekening bank, e-wallet, atau tunai.

Saldo rekening dihitung dari saldo awal + transaksi pemasukan - transaksi pengeluaran + transfer masuk - transfer keluar. Transaksi lama tetap dipertahankan; untuk memasukkannya ke saldo rekening, edit transaksi lama dan pilih rekening yang sesuai. Transfer internal tidak masuk ke total pemasukan/pengeluaran dashboard.

Catatan: rekening yang sudah memiliki transaksi atau riwayat transfer tidak dapat dihapus dari UI agar histori tidak rusak.
