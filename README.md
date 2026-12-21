# SIIMA (siima.scientaz.id)

Situs tiga bahasa (Indonesia, Inggris, Arab) untuk SIIMA (Smart Islamic Institution Management & Cashless System), artikel "Business Model Innovation for AI-Powered Face Recognition Point-of-Sale Systems", Universitas Darussalam Gontor, Expo I2ASPO 2026. Berisi Beranda, Artikel (PDF), Tim, Kalkulator POS, Prototipe wajah (`dompet-wajah-santri.html`), Galeri, dan Testimoni.

Situs statis tanpa proses build. Dipublikasikan dengan GitHub Pages (branch `main`, folder root) di domain `siima.scientaz.id` (lihat `CNAME`).

## Backend (Supabase)

Proyek Supabase: **Website science** (`rxfmwgubbmwlyxeefbdk`). Skema ada di `supabase/siima.sql`. Halaman memanggil REST API Supabase langsung dari `index.html` memakai kunci *publishable* (publik, aman di browser). Jangan pernah memasukkan service_role / secret key ke repo ini.

| Tabel | Isi | Aturan akses publik |
|---|---|---|
| `siima_testimoni` | Testimoni pengunjung (nama, asal, bintang, pesan) | Kirim: boleh (status otomatis `menunggu`). Baca: hanya yang `disetujui`. Ubah/hapus: tidak. Maks. 20 kiriman per 10 menit. |
| `siima_data` (+ `siima_data_riwayat`) | Semua data prototipe dalam satu dokumen JSON: akun santri/ustadz (termasuk PIN dan saldo), akun wali & pengelola (kata sandi di-hash SHA-256), jadwal, absensi, transaksi. Tanpa templat/foto wajah. Skema: `supabase/siima-data.sql` | Tabel tertutup. Hanya lewat RPC `siima_data_ambil` (siapa pun bisa membaca) dan `siima_data_simpan` (cek versi; peramban menggabungkan per catatan). Cadangan otomatis maks. tiap 30 menit, 50 terakhir, di `siima_data_riwayat`. |
| `siima_wajah` | Templat wajah prototipe (128 angka face-api.js) + nama, NIS/NIP, kelas, asrama. Tanpa foto, PIN, saldo. Skema: `supabase/siima-wajah.sql` | Tabel tertutup (RLS tanpa policy, semua hak dicabut). Hanya lewat RPC: `siima_wajah_daftar` (tanpa templat), `siima_wajah_cocokkan` (pencocokan di server, hanya id + jarak), `siima_wajah_simpan` / `siima_wajah_hapus` (butuh kunci acak perangkat pendaftar). Hapus otomatis setelah 90 hari, maks. 30 pendaftaran per 10 menit, 500 wajah. |

**Menyetujui testimoni:** Supabase -> Table Editor -> `siima_testimoni` -> ubah `status` dari `menunggu` ke `disetujui` (atau `ditolak`).

## Catatan

- Prototipe wajah memakai face-api.js dari cdn.jsdelivr.net dan kamera peramban (perlu HTTPS). Semua datanya (akun, saldo, absensi, jadwal, transaksi, akun wali/pengelola) dibagikan ke semua perangkat lewat `siima_data`; tiap perangkat juga menyimpan salinan lokal sehingga tetap jalan offline dan mengirim perubahannya saat online. Wajah yang didaftarkan dikirim ke `siima_wajah` dan dicocokkan di server. Karena data bersama bisa dibaca siapa pun, pengunjung diingatkan untuk tidak memakai PIN/kata sandi sungguhan. Tombol "Hapus semua data" mereset data di semua perangkat.
- Memulihkan data yang terhapus: Supabase -> SQL Editor -> lihat `siima_data_riwayat`, lalu salin `data` yang diinginkan ke `siima_data` (baris id 1) dan naikkan `versi`.
- Video penjelasan `video/penjelasan.mp4` (4:40, 1080p, sekitar 10 MB, dikompres dari video asli) tampil di Beranda lewat `VIDEO_SRC` di `index.html`. Poster: `video/poster.jpg`.
- Galeri menampilkan foto tetap `foto/galeri-N.jpg` (ukuran penuh, maks. 1440 px) dan `foto/galeri-N-kecil.jpg` (gambar kecil). Pengunjung tidak bisa mengunggah foto. Untuk menambah foto: simpan kedua ukuran di `foto/`, tambahkan namanya ke `GAL` di `index.html`, dan tambahkan keterangannya ke `gal` di tiap bahasa (id, en, ar).

## Mencoba di komputer

Jalankan `python3 -m http.server` di folder ini, lalu buka `http://localhost:8000`.
