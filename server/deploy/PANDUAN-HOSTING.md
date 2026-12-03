# Panduan hosting PAMAS

Isi zip ini:

```
index.mjs        ← server (aplikasi web + API OTP dalam satu port)
otp_core.mjs
package.json     ← tanpa dependency (npm install tidak memasang apa pun)
.env.example     ← salin jadi .env lalu isi
web/             ← aplikasi PAMAS (Flutter web)
deploy/          ← contoh config untuk VPS biasa (nginx, systemd)
```

## A. Panel Betabotz Host / Pterodactyl (server "Node.js")

1. **Files** → Upload `pamas-hosting.zip` → klik ⋮ pada file → **Unarchive**.
   Pastikan `index.mjs` berada langsung di folder utama (bukan di dalam subfolder).
2. **Files** → buat file baru bernama `.env`, salin isi `.env.example`, lalu isi:
   - `WHATSAPP_BOT_NUMBER` — nomor bot (62xxx)
   - `WHATSAPP_BOT_WEBHOOK_SECRET` — minimal 32 karakter acak
3. **Startup** → ubah file utama (*Main file* / *JS file*) menjadi **`index.mjs`**.
   Tidak perlu memasang package tambahan.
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
2. Isi environment bot (atau langsung di bagian `pamasOtpConfig` dalam file):
   ```
   PAMAS_API_BASE_URL=<alamat hosting PAMAS>/api
   PAMAS_OTP_WEBHOOK_SECRET=<sama persis dengan WHATSAPP_BOT_WEBHOOK_SECRET>
   PAMAS_OTP_KEYWORD=PAMAS
   ```
3. Restart bot. Tes: kirim `PAMAS` ke nomor bot → dibalas kode.

## C. VPS biasa (opsional)

Ekstrak ke `/var/www/pamas`, isi `.env` (aktifkan `PORT/HOST/TRUST_PROXY`),
lalu pakai `deploy/pamas-otp.service` (systemd) dan `deploy/nginx-pamas.conf`
(nginx + certbot untuk HTTPS).
