#!/usr/bin/env bash
# Buat paket siap unggah di folder release/:
#   pamas-hosting.zip  → hosting (panel Betabotz/Pterodactyl atau VPS):
#                        aplikasi web + server OTP dalam satu folder
#   pamas-otp.js       → plugin, salin ke folder plugins/ bot WhatsApp
#
# Pemakaian (dari root project):   bash server/deploy/make-release.sh
#
# Aplikasi dibuild dengan alamat API relatif "/api", jadi zip yang sama bisa
# dipasang di domain/port mana pun tanpa build ulang.
set -euo pipefail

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
cp server/index.mjs server/otp_core.mjs server/user_store.mjs server/portal_data_store.mjs "$STAGE/"
cp server/deploy/hosting.env.example "$STAGE/.env.example"
cp server/deploy/PANDUAN-HOSTING.md "$STAGE/PANDUAN-HOSTING.md"
cp server/deploy/pamas-otp.service server/deploy/nginx-pamas.conf "$STAGE/deploy/"
cat > "$STAGE/package.json" <<'JSON'
{
  "name": "pamas",
  "private": true,
  "type": "module",
  "main": "index.mjs",
  "scripts": { "start": "node index.mjs" },
  "engines": { "node": ">=18" }
}
JSON
(cd "$STAGE" && zip -qr ../pamas-hosting.zip .)
rm -rf "$STAGE"

echo "==> Menyalin plugin bot"
cp server/whatsapp-bot/pamas-otp.js "$OUT/pamas-otp.js"

echo
echo "Selesai:"
ls -lh "$OUT"
echo
echo "Hosting : upload release/pamas-hosting.zip → Unarchive → isi .env → start 'index.mjs'"
echo "Bot WA  : salin release/pamas-otp.js ke folder plugins/ bot"
