#!/usr/bin/env bash
# Buat paket siap unggah di folder release/:
#   pamas-hosting.zip  → hosting (panel Betabotz/Pterodactyl atau VPS):
#                        aplikasi web + server OTP + file .env yang sudah jadi
#   pamas-otp.js       → plugin, salin ke folder plugins/ bot WhatsApp
#
# Pemakaian (dari root project):
#   bash server/deploy/make-release.sh [alamat-hosting]
#   contoh: bash server/deploy/make-release.sh https://pamas.btzcloud.my.id
#
# Secret acak dibuat sekali (lalu dipakai ulang) dan ditulis ke .env (zip) DAN
# ke pamas-otp.js, jadi keduanya otomatis cocok. Bila alamat hosting diberikan,
# alamat itu juga langsung diisi di pamas-otp.js.
#
# Aplikasi dibuild dengan alamat API relatif "/api", jadi zip yang sama bisa
# dipasang di domain/port mana pun tanpa build ulang.
set -euo pipefail

PUBLIC_URL="${1:-}"
PUBLIC_URL="${PUBLIC_URL%/}"
if [[ -n "$PUBLIC_URL" && ! "$PUBLIC_URL" =~ ^https?://[^/]+$ ]]; then
  echo "Alamat hosting harus seperti https://pamas.domain.com (tanpa /api)" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT="release"
STAGE="$OUT/pamas"

echo "==> Build Flutter web (API: /api)"
flutter build web --release --dart-define=PAMAS_API_BASE_URL=/api

echo "==> Menyusun paket hosting"
rm -rf "$OUT"
mkdir -p "$STAGE/deploy"
cp -r build/web "$STAGE/web"
# run.js = file start yang dijalankan otomatis oleh panel Betabotz.
cp server/run.js server/index.mjs server/otp_core.mjs server/tunnel.mjs \
   server/auto_update.mjs server/user_store.mjs server/portal_data_store.mjs server/package.json "$STAGE/"
# Secret disimpan di server/deploy/.release-secret (tidak ikut git) agar build
# berikutnya memakai secret yang SAMA — .env lama dan plugin lama tetap cocok.
# Untuk memakai secret yang sudah terpasang, tulis secret itu ke file tersebut.
SECRET_FILE="server/deploy/.release-secret"
if [[ -s "$SECRET_FILE" ]]; then
  SECRET="$(tr -d '[:space:]' < "$SECRET_FILE")"
  echo "==> Memakai secret yang sama dengan build sebelumnya ($SECRET_FILE)"
else
  SECRET="$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")"
  (umask 077 && printf '%s\n' "$SECRET" > "$SECRET_FILE")
  echo "==> Secret baru dibuat dan disimpan di $SECRET_FILE"
fi
if [[ ${#SECRET} -lt 32 ]]; then
  echo "Secret di $SECRET_FILE kurang dari 32 karakter" >&2
  exit 1
fi
sed -e "s#ISI_SECRET_ACAK_MINIMAL_32_KARAKTER#$SECRET#" \
    -e "s#^CORS_ALLOWED_ORIGINS=ISI_ALAMAT_HOSTING_PAMAS#CORS_ALLOWED_ORIGINS=$PUBLIC_URL#" \
  server/deploy/hosting.env.example > "$STAGE/.env"
cp server/deploy/PANDUAN-HOSTING.md "$STAGE/PANDUAN-HOSTING.md"
cp server/deploy/pamas-otp.service server/deploy/nginx-pamas.conf "$STAGE/deploy/"
(cd "$STAGE" && zip -qr ../pamas-hosting.zip .)
rm -rf "$STAGE"

echo "==> Menyiapkan plugin bot (secret sama dengan .env)"
sed "s#ISI_SECRET_DARI_ENV_HOSTING#$SECRET#" \
  server/whatsapp-bot/pamas-otp.js > "$OUT/pamas-otp.js"
if [[ -n "$PUBLIC_URL" ]]; then
  sed -i "s#ISI_ALAMAT_HOSTING_PAMAS/api#$PUBLIC_URL/api#" "$OUT/pamas-otp.js"
fi

echo
echo "Selesai:"
ls -lh "$OUT"
echo
echo "Hosting : upload release/pamas-hosting.zip → Unarchive → di .env isi WHATSAPP_BOT_NUMBER → Start"
if [[ -n "$PUBLIC_URL" ]]; then
  echo "Bot WA  : salin release/pamas-otp.js ke plugins/ bot (alamat & secret sudah terisi) → restart bot"
else
  echo "Bot WA  : salin release/pamas-otp.js ke plugins/ bot, isi ALAMAT_API_PAMAS → restart bot"
fi
echo "Secret sudah otomatis sama di .env dan pamas-otp.js — jangan bagikan kedua file ini."
