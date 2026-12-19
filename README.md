# SIIMA (siima.scientaz.id)

Situs tiga bahasa (Indonesia, Inggris, Arab) untuk SIIMA (Smart Islamic Institution Management & Cashless System), artikel "Business Model Innovation for AI-Powered Face Recognition Point-of-Sale Systems", Universitas Darussalam Gontor, Expo I2ASPO 2026. Berisi Beranda, Artikel (PDF), Tim, Kalkulator POS, Prototipe wajah (`dompet-wajah-santri.html`), Galeri, dan Testimoni.

Situs statis tanpa proses build. Dipublikasikan dengan GitHub Pages (branch `main`, folder root) di domain `siima.scientaz.id` (lihat `CNAME`).

## Backend (Supabase)

Proyek Supabase: **Website science** (`rxfmwgubbmwlyxeefbdk`). Skema ada di `supabase/siima.sql`. Halaman memanggil REST API Supabase langsung dari `index.html` memakai kunci *publishable* (publik, aman di browser). Jangan pernah memasukkan service_role / secret key ke repo ini.

| Tabel | Isi | Aturan akses publik |
|---|---|---|
| `siima_testimoni` | Testimoni pengunjung (nama, asal, bintang, pesan) | Kirim: boleh (status otomatis `menunggu`). Baca: hanya yang `disetujui`. Ubah/hapus: tidak. Maks. 20 kiriman per 10 menit. |

**Menyetujui testimoni:** Supabase -> Table Editor -> `siima_testimoni` -> ubah `status` dari `menunggu` ke `disetujui` (atau `ditolak`).

## Catatan

- Prototipe wajah memakai face-api.js dari cdn.jsdelivr.net dan kamera peramban (perlu HTTPS). Semua datanya tersimpan di peramban pengunjung saja. Akun contoh dibuat dengan PIN/kata sandi acak di peramban, dan pengunjung masuk lewat tombol "Coba sebagai ...".
- Video penjelasan `video/penjelasan.mp4` belum ada; Beranda menampilkan "Video penjelasan segera hadir". Setelah video diunggah ke folder `video/`, isi `VIDEO_SRC` di `index.html` dengan `'video/penjelasan.mp4'`.
- Galeri menampilkan foto tetap `foto/galeri-N.jpg` (ukuran penuh, maks. 1440 px) dan `foto/galeri-N-kecil.jpg` (gambar kecil). Pengunjung tidak bisa mengunggah foto. Untuk menambah foto: simpan kedua ukuran di `foto/`, tambahkan namanya ke `GAL` di `index.html`, dan tambahkan keterangannya ke `gal` di tiap bahasa (id, en, ar).

## Mencoba di komputer

Jalankan `python3 -m http.server` di folder ini, lalu buka `http://localhost:8000`.
