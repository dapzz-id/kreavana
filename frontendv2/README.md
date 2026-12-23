# Kreavana web (`frontendv2`)

Frontend website berbasis Next.js. Aplikasi Flutter di `../frontend` tetap digunakan untuk mobile. Layanan Laravel di `../backend` dan `../users_api` tidak diubah.

## Menjalankan

1. Salin `.env.example` ke `.env.local`, lalu isi `API_BASE_URL` dengan URL API Laravel yang dapat dijangkau server Next.js. Gunakan URL HTTPS di produksi.
2. Jalankan `npm install` lalu `npm run dev`.
3. Buka `http://localhost:3000`.

Halaman publik membaca data langsung dari API Laravel. Saat API tidak tersedia atau tidak ada data, halaman menampilkan keadaan kosong. Fitur akun dan transaksi yang memerlukan sesi belum dipindahkan ke web ini.
