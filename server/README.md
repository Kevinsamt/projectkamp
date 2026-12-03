# Server OTP WhatsApp PAMAS

Backend kecil (Node.js, **tanpa dependency npm**) untuk login/daftar dengan kode
OTP lewat bot WhatsApp. Alurnya "terbalik", sama seperti plugin MarketingSTB:

```
Pengguna ──"PAMAS"──▶ Bot WhatsApp ──POST /api/whatsapp/incoming──▶ Server
Pengguna ◀──"Kode masuk PAMAS kamu: 123456"── Bot ◀──{ reply }────── Server
Aplikasi ──POST /api/otp/verify { phone, code }──▶ Server ──{ verified }──▶
```

Karena kode dikirim ke nomor **pengirim pesan**, verifikasi membuktikan
pengguna memegang nomor WhatsApp tersebut.

| Endpoint | Dipanggil oleh | Keterangan |
|---|---|---|
| `GET /api/health` | monitoring | `{ ok: true }` |
| `GET /api/otp/config` | aplikasi | nomor bot, kata kunci, masa berlaku |
| `POST /api/whatsapp/incoming` | plugin bot | header `x-bot-webhook-secret`; body `{ from, text }` → `{ reply }` |
| `POST /api/otp/verify` | aplikasi | body `{ phone, code }` → `{ verified }` |

Pengamanan: kode 6 digit disimpan sebagai HMAC (tidak polos), sekali pakai,
berlaku 5 menit, maks 5 kali salah; maks 1 kode / 30 detik dan 5 kode /
15 menit per nomor; maks 30 verifikasi / 5 menit per IP; secret bot
dibandingkan secara *timing-safe*; CORS hanya untuk domain di `.env`.

> Kode tersimpan di memori: bila server restart, kode yang belum dipakai
> hangus (pengguna cukup kirim "PAMAS" lagi).

## Jalankan lokal

```bash
cp server/.env.example server/.env      # lalu isi
node server/index.mjs                   # membaca server/.env
node --test server/otp.test.mjs          # test
```

Simulasi pesan dari bot (tanpa WhatsApp):

```bash
curl -s localhost:8001/api/whatsapp/incoming \
  -H 'content-type: application/json' \
  -H "x-bot-webhook-secret: $SECRET" \
  -d '{"from":"6281234567890","text":"PAMAS"}'
```

## Hosting (panel Betabotz/Pterodactyl atau VPS)

```bash
bash server/deploy/make-release.sh
```

Hasilnya di `release/`:

| File | Diunggah ke | Isi |
|---|---|---|
| `pamas-hosting.zip` | **Hosting** | `index.mjs` + `web/` (aplikasi) + `.env.example` + panduan |
| `pamas-otp.js` | **Bot WhatsApp** (folder `plugins/`) | plugin OTP PAMAS |

`index.mjs` menyajikan aplikasi web **dan** `/api` di satu port (memakai
`SERVER_PORT` dari panel), membaca `.env` sendiri, tanpa `npm install`.
Aplikasi dibuild dengan API relatif `/api`, jadi zip yang sama jalan di
domain/port mana pun. Langkah lengkap: `server/deploy/PANDUAN-HOSTING.md`
(ikut di dalam zip).

Yang **tidak** perlu diunggah: `lib/`, `android/`, `test/`, `php/`,
`admin-staff-panel-web/`, `marketingstb-otp.js`, `env.example`, `.dart_tool/`.

## Pasang plugin di bot WhatsApp

1. Salin `server/whatsapp-bot/pamas-otp.js` ke folder `plugins/` bot.
2. Set environment bot, lalu restart bot:
   ```
   PAMAS_API_BASE_URL=https://pamas.domainkamu.my.id/api
   PAMAS_OTP_WEBHOOK_SECRET=<sama dengan WHATSAPP_BOT_WEBHOOK_SECRET>
   PAMAS_OTP_KEYWORD=PAMAS
   ```
3. Tes: kirim `PAMAS` ke nomor bot → harus dibalas kode.

Kata kunci sengaja `PAMAS` (bukan `LOGIN`) supaya tidak bentrok bila bot yang
sama juga menjalankan plugin MarketingSTB.

## Belum termasuk

- **OTP Gmail**: belum ada server email; kanal Gmail di aplikasi masih mode
  demo. Butuh SMTP (mis. Gmail App Password) bila mau diaktifkan.
- **Data aplikasi** (anggota, postingan, lowongan) masih tersimpan di memori
  browser — server ini hanya menangani OTP.
