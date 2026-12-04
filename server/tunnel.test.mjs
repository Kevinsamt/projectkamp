// Jalankan: node --test server/tunnel.test.mjs  (tanpa internet: cloudflared palsu)
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { existsSync, mkdtempSync, statSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { cloudflaredDownloadUrl, extractQuickTunnelUrl, startTunnel } from './tunnel.mjs';

const TOKEN = 'eyJ' + 'a'.repeat(120);

// "cloudflared" palsu: cek token ada di env (bukan argumen), cetak log, keluar.
const FAKE = `#!/bin/sh
case "$*" in *eyJ*) echo "ERR token bocor di argumen"; exit 9;; esac
[ -n "$TUNNEL_TOKEN" ] || { echo "ERR TUNNEL_TOKEN kosong"; exit 8; }
echo "2026-12-03T00:00:00Z INF Registered tunnel connection connIndex=0"
echo "2026-12-03T00:00:00Z INF baris biasa yang tidak ditampilkan"
exit 1
# ${'#'.repeat(1200)}
`;

test('URL unduhan sesuai arsitektur', () => {
  assert.match(cloudflaredDownloadUrl('x64', {}), /cloudflared-linux-amd64$/);
  assert.match(cloudflaredDownloadUrl('arm64', {}), /cloudflared-linux-arm64$/);
});

test('extractQuickTunnelUrl membaca link trycloudflare.com dari output log', () => {
  assert.equal(
    extractQuickTunnelUrl('2026-12-04T07:00:00Z INF |  https://pamas-demo-123.trycloudflare.com  |'),
    'https://pamas-demo-123.trycloudflare.com',
  );
  assert.equal(extractQuickTunnelUrl('Registered tunnel connection'), null);
});

test('tanpa token / token contoh: tunnel tidak jalan', async () => {
  const logs = [];
  const log = (l) => logs.push(l);
  assert.equal(await startTunnel(tmpdir(), { env: {}, log }), null);
  assert.equal(
    await startTunnel(tmpdir(), { env: { CLOUDFLARE_TUNNEL_TOKEN: 'ISI_TOKEN' }, log }),
    null,
  );
  assert.match(logs.join('\n'), /belum diisi dengan benar/);
});

test('dengan token: unduh, jalankan, token lewat env, restart otomatis', async () => {
  let downloads = 0;
  const server = createServer((req, res) => {
    downloads += 1;
    res.end(FAKE);
  }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  const dir = mkdtempSync(join(tmpdir(), 'pamas-tunnel-'));
  const logs = [];
  try {
    const env = {
      ...process.env,
      CLOUDFLARE_TUNNEL_TOKEN: TOKEN,
      CLOUDFLARED_DOWNLOAD_URL: `http://127.0.0.1:${server.address().port}/cloudflared`,
    };
    const tunnel = await startTunnel(dir, { env, log: (l) => logs.push(l), maxRestarts: 1 });
    assert.ok(tunnel);
    await new Promise((r) => setTimeout(r, 2600)); // 1 restart setelah 2 detik
    tunnel.stop();

    const bin = join(dir, 'bin', 'cloudflared');
    assert.ok(existsSync(bin));
    assert.ok(statSync(bin).mode & 0o100, 'bisa dieksekusi');
    const text = logs.join('\n');
    assert.match(text, /Registered tunnel connection/);
    assert.doesNotMatch(text, /baris biasa/);
    assert.doesNotMatch(text, /bocor|TUNNEL_TOKEN kosong/);
    assert.match(text, /dijalankan ulang dalam 2 detik/);
    assert.equal(tunnel.restarts >= 1, true);

    // Jalankan lagi: tidak mengunduh ulang.
    const again = await startTunnel(dir, { env, log: () => {}, maxRestarts: 0 });
    again.stop();
    assert.equal(downloads, 1);
  } finally {
    server.close();
  }
});
