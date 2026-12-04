# Panduan hosting PAMAS

ZIP update Pterodactyl ini berisi:

```
run.js           ← file startup yang dipilih di panel
index.mjs        ← server (web + API OTP satu port)
otp_core.mjs
auth_store.mjs   ← akun, password hash, dan nomor OTP admin
package.json
package-lock.json
.env.example     ← template konfigurasi; bukan `.env` aktif
PANDUAN-HOSTING.md
web/             ← aplikasi PAMAS terbaru
```

Arsip update ini sengaja **tidak** berisi `.env` atau `data/accounts.json`.
Ekstrak di folder server yang sama agar keduanya tetap aman.

## A. Panel Betabotz Host / Pterodactyl (server "Node.js")

1. **Files** → unggah `pamas-pterodactyl-full.zip` ke folder server yang berisi
   `run.js` saat ini → pilih **Unarchive/Extract here**. Isi arsip berada
   langsung di akar ZIP, bukan dibungkus folder tambahan. Izinkan file aplikasi
   ditimpa. Jangan hapus `.env` atau `data/accounts.json`.
2. **Startup** → pastikan *Main file* adalah **`run.js`**. ZIP membawa
   `package.json` tanpa dependency tambahan; tidak perlu menjalankan `npm install`.
3. **Console** → restart server. Harus muncul:
   `PAMAS OTP server di http://0.0.0.0:<port> ... + aplikasi web dari ...`
4. **Network** lihat port, atau **Subdomain** untuk alamat yang rapi.
   Buka alamat itu di browser → aplikasi PAMAS tampil.
   Cek API: `<alamat>/api/health` → `{"ok":true}`.
   Bila health API berhasil tetapi halaman utama 404, pastikan
   `web/index.html` berada di sebelah `index.mjs` pada folder server.

## B. Plugin bot WhatsApp

1. Salin file terpisah `release/pamas-otp.js` ke folder `plugins/` bot,
   timpa plugin PAMAS yang lama, lalu restart bot.
2. Buka file itu, bagian **PENGATURAN** paling atas:
   - `ALAMAT_API_PAMAS` → sudah diarahkan ke `https://stbhinneka.my.id/api`.
   - `SECRET_WEBHOOK` → sudah terisi otomatis, jangan diubah
3. Kirim **`PAMAS`** ke bot lewat chat pribadi. Huruf besar/kecil bebas;
   kata yang sama dipakai untuk login, pendaftaran, reset password, dan
   kirim ulang OTP.

   | Kirim ke bot | Balasan bot | Dipakai di aplikasi |
   |---|---|---|
   | `PAMAS`, `pamas`, atau `.Pamas` | *Kode verifikasi PAMAS: 123456* | Login, daftar, reset password, OTP admin |

   Server menerima `PAMAS` tanpa mengubah isi `.env`; kata lama yang sudah
   tercantum di `.env` tetap diterima sebagai alias oleh API. Untuk meminta kode
   lagi, kirim ulang `PAMAS` setelah masa tunggu yang dibalas bot selesai
   (minimal 30 detik).
   Login anggota/staff menggunakan email atau nomor WhatsApp dan password,
   kemudian wajib OTP WhatsApp. Menu **Lupa password** mengirim OTP ke nomor
   yang terdaftar sebelum password dapat diatur ulang. Pendaftaran meminta
   email, WhatsApp, dan password, lalu memverifikasi OTP WhatsApp. Login Google
   tidak digunakan.

> Admin masuk melalui tombol **Login Admin** memakai email/password dari `.env`.
> Admin tanpa nomor WhatsApp terverifikasi tidak meminta OTP. Setelah admin
> menambahkan nomor WhatsApp di **Pengaturan akun** dan memverifikasinya dengan
> OTP, login admin berikutnya wajib OTP ke nomor tersebut.
> Password admin tidak direset lewat WhatsApp; ubah nilainya di `.env`, lalu
> restart server. Autentikasi anggota dan nomor MFA admin disimpan di
> `data/accounts.json` pada server; password disimpan sebagai hash. Folder `data`
> harus tetap berada di disk yang persisten di hosting. Jangan hapus file itu;
> buat backup berkala dan batasi aksesnya. `.env` tidak diubah oleh fitur ini.
> Data portal seperti lowongan dan aktivitas masih in-memory, jadi perubahan
> tersebut belum tersimpan permanen setelah server dimulai ulang.
> Staff dapat menambahkan lowongan dari tab **Lowongan**. Edit/hapus lowongan
> tetap khusus admin; admin juga tetap mendapat tab Postingan dan Anggota seperti staff.

## C. VPS biasa (opsional)

Ekstrak ke `/var/www/pamas`, isi `.env` (nomor bot, aktifkan `PORT/HOST/TRUST_PROXY`),
lalu pakai `deploy/pamas-otp.service` (systemd) dan `deploy/nginx-pamas.conf`
(nginx + certbot untuk HTTPS).

## D. Bila bot membalas "Layanan kode PAMAS sedang gangguan (kode: …)"

Kode di balasan WhatsApp menunjukkan penyebabnya (detail lengkap ada di
Console bot, baris `[PAMAS OTP] Gangguan …`):

| Kode | Artinya | Perbaikan |
|---|---|---|
| `SECRET` | Secret di plugin ≠ secret di `.env` hosting | Samakan `SECRET_WEBHOOK` (pamas-otp.js) dengan `WHATSAPP_BOT_WEBHOOK_SECRET` (.env), restart bot & server |
| `ALAMAT` | Alamat API salah | `ALAMAT_API_PAMAS` harus diakhiri `/api` |
| `SAMBUNGAN-ECONNREFUSED` | Server PAMAS mati / port salah | Start server di panel; cek port di menu Network |
| `SAMBUNGAN-ENOTFOUND` | Domain tidak dikenal | Cek ejaan alamat / subdomain |
| `SAMBUNGAN-ERR_SSL_…` / `EPROTO` | `https` dipakai ke alamat yang hanya `http` | Ganti ke `http://`, atau pakai subdomain ber-HTTPS |
| `SAMBUNGAN-TimeoutError` | Server tidak menjawab 10 detik | Alamat tidak bisa dijangkau dari server bot |
| `BUKAN-JSON` | Alamat mengarah ke halaman lain | Cek `ALAMAT_API_PAMAS` |

Cek cepat dari browser: buka `<alamat>/api/health` → harus `{"ok":true}`.
Bila build ulang dengan `make-release.sh`, secret lama dipakai lagi
(`server/deploy/.release-secret`), jadi plugin & `.env` tetap cocok.
