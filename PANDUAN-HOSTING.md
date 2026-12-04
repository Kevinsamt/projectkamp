# Panduan hosting PAMAS

Isi zip ini:

```
run.js           ← file start (dijalankan otomatis oleh panel)
index.mjs        ← server (aplikasi web + API OTP dalam satu port)
otp_core.mjs
package.json     ← tanpa dependency (npm install tidak memasang apa pun)
.env             ← pengaturan (secret sudah terisi, tinggal isi nomor bot)
web/             ← aplikasi PAMAS (Flutter web)
deploy/          ← contoh config untuk VPS biasa (nginx, systemd)
```

## A. Panel Betabotz Host / Pterodactyl (server "Node.js")

1. **Files** → Upload `pamas-hosting.zip` → klik ⋮ pada file → **Unarchive**.
   Pastikan `run.js` berada langsung di folder utama (bukan di dalam subfolder),
   dan hapus `run.js`/file lama bawaan panel bila ada yang bentrok.
2. **Files** → buka file **`.env`** → isi `WHATSAPP_BOT_NUMBER` dengan nomor bot
   (format 62xxx) → Save. Secret sudah terisi otomatis dan sudah sama dengan
   yang ada di `pamas-otp.js`. (Bila `.env` tidak terlihat, aktifkan tampilan
   file tersembunyi atau buka lewat SFTP.)
3. **Startup** → pastikan file utama (*Main file*) adalah **`run.js`**
   (biasanya sudah default). Tidak perlu memasang package tambahan.
4. **Console** → **Start**. Harus muncul:
   `PAMAS OTP server di http://0.0.0.0:<port> ... + aplikasi web dari ...`
5. **Network** lihat port, atau **Subdomain** untuk alamat yang rapi.
   Buka alamat itu di browser → aplikasi PAMAS tampil.
   Cek API: `<alamat>/api/health` → `{"ok":true}`.

> Bila panel menolak upload zip yang besar, upload lewat **SFTP**
> (Settings → SFTP Details, password sama dengan password panel) memakai
> FileZilla/WinSCP, lalu Unarchive dari menu Files.

## B. Plugin bot WhatsApp

1. Salin `pamas-otp.js` ke folder `plugins/` bot.
2. Buka file itu, bagian **PENGATURAN** paling atas:
   - `ALAMAT_API_PAMAS` → alamat hosting + `/api`
     (sudah terisi bila `make-release.sh` dijalankan dengan alamat hosting)
   - `SECRET_WEBHOOK` → sudah terisi otomatis, jangan diubah
   - `PERINTAH_OTP` → kata yang dikirim pengguna (bawaan `PAMAS`)
3. Restart bot. Di console bot harus muncul:
   `[PAMAS OTP] Tersambung ke https://…/api/health`.
   Bila muncul "Tidak bisa menghubungi …", server PAMAS belum bisa dibuka
   dari server bot (cek alamat, server sudah Start, tunnel aktif).
4. Tes dari WhatsApp:

   | Kirim ke bot | Balasan bot |
   |---|---|
   | `PAMAS` | *Kode verifikasi PAMAS kamu: 123456* |

   Kata yang sama dipakai untuk daftar, masuk, ganti nomor, dan kirim ulang
   kode. Tombol **Buka WhatsApp** di aplikasi langsung mengisi pesannya.

> Bila pengguna dibalas *"Layanan kode PAMAS sedang gangguan (kode: X)"*,
> buka console bot. Arti kode: `PENGATURAN` = plugin belum diisi;
> `SAMBUNGAN-…` = alamat tidak bisa dihubungi; `ALAMAT` / `BUKAN-JSON` =
> alamat salah (harus diakhiri `/api`); `SECRET` = secret plugin ≠ `.env`.
> Balasan tanpa "(kode: …)" berarti bot masih memakai plugin versi lama:
> ganti dengan `pamas-otp.js` terbaru lalu restart bot.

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

## E. Alamat publik dengan Cloudflare Tunnel (mis. pamas.stbhinneka.my.id)

Dipakai bila port panel tidak bisa dibuka dari internet. Server PAMAS yang
menyambung keluar ke Cloudflare; HTTPS otomatis, gratis.

1. Buka **https://one.dash.cloudflare.com** → pilih akun → **Networks →
   Tunnels** → **Create a tunnel** → pilih **Cloudflared** → nama: `pamas`
   → **Save tunnel**.
2. Di halaman instalasi, salin **token**-nya saja: teks panjang yang diawali
   `eyJ...` (dari perintah `cloudflared service install eyJ...`).
   Tidak perlu menjalankan perintah instalasinya.
3. **Next** → tab **Public Hostname** → isi:
   - Subdomain: `pamas`
   - Domain: `stbhinneka.my.id`
   - Service Type: `HTTP`
   - URL: `localhost:8005` (port dari panel — lihat baris
     `[tunnel] ... http://localhost:<port>` di Console)
   → **Save**.
4. Di panel: **Files → .env** → isi `CLOUDFLARE_TUNNEL_TOKEN=eyJ...` → Save →
   **Restart**. Console harus menampilkan:
   `[tunnel] Cloudflare Tunnel dijalankan.` lalu
   `[tunnel] ... Registered tunnel connection ...`
5. Buka `https://pamas.stbhinneka.my.id/api/health` → `{"ok":true}`.

Catatan: alamat utama `stbhinneka.my.id` dan server lain tidak terpengaruh;
tunnel hanya menambah subdomain `pamas`.

## F. Auto-update otomatis dari GitHub (tanpa upload zip ulang)

Setiap push ke branch `main` otomatis mem-build `web/` + server via GitHub Actions
(`.github/workflows/deploy-branch.yml`) lalu mendorong paket siap pakai ke branch `deploy`.

- Saat `run.js` dijalankan di hosting/VPS (tidak ada folder `.git` di atasnya, atau `AUTO_UPDATE_ENABLED=1`),
  server memeriksa `version.json` di branch `deploy` tiap 60 detik.
- Jika ada rilis baru, server mengunduh dan memperbarui kode + `web/` tanpa menyentuh
  `.env`, `data/`, atau `bin/`, lalu otomatis restart.
- Untuk pemasangan pertama di server Linux / Betabotz Host via Console/SSH (sekali saja):
  ```bash
  curl -fsSL https://github.com/Kevinsamt/projectkamp/archive/refs/heads/deploy.tar.gz | tar -xz --strip-components=1
  ```
  Setelah itu cukup isi `.env` (dari `.env.example`) lalu jalankan `node run.js` — update berikutnya tertarik otomatis.
