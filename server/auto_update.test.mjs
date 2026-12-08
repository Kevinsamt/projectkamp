// Jalankan: node --test server/auto_update.test.mjs
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import {
  assertAllowedUpdateHost,
  checkAndApplyUpdate,
  shouldEnableAutoUpdate,
} from './auto_update.mjs';

test('shouldEnableAutoUpdate otomatis mati di git repo dev dan aktif di folder hosting', () => {
  const root = mkdtempSync(join(tmpdir(), 'pamas-dev-'));
  const srvDir = join(root, 'server');
  mkdirSync(join(root, '.git'));
  mkdirSync(srvDir);

  assert.equal(shouldEnableAutoUpdate(srvDir, {}), false);
  assert.equal(shouldEnableAutoUpdate(srvDir, { AUTO_UPDATE_ENABLED: '1' }), true);

  const hostingDir = mkdtempSync(join(tmpdir(), 'pamas-host-'));
  assert.equal(shouldEnableAutoUpdate(hostingDir, {}), true);
  assert.equal(shouldEnableAutoUpdate(hostingDir, { AUTO_UPDATE_ENABLED: '0' }), false);
});

test('checkAndApplyUpdate memperbarui web/ & kode server tanpa menyentuh .env atau data/', async () => {
  const hostDir = mkdtempSync(join(tmpdir(), 'pamas-upd-'));
  mkdirSync(join(hostDir, 'data'), { recursive: true });
  mkdirSync(join(hostDir, 'web'), { recursive: true });
  writeFileSync(join(hostDir, '.env'), 'WHATSAPP_BOT_NUMBER=6281233554992\n');
  writeFileSync(join(hostDir, 'data', 'pamas-users.json'), '{"users":[{"id":"u-custom"}]}');
  writeFileSync(join(hostDir, 'index.mjs'), '// old\n');
  writeFileSync(join(hostDir, 'web', 'index.html'), '<h1>OLD</h1>');
  writeFileSync(join(hostDir, 'version.json'), JSON.stringify({ commit: 'oldsha111', short: 'oldsha1' }));

  const fakeFetch = async (url) => {
    if (String(url).includes('version.json')) {
      return new Response(JSON.stringify({ commit: 'newsha222', short: 'newsha2' }), { status: 200 });
    }
    return new Response(Buffer.alloc(2048, 65), { status: 200 });
  };

  const fakeExtract = async (_archive, stageDir) => {
    mkdirSync(join(stageDir, 'web'), { recursive: true });
    writeFileSync(join(stageDir, 'index.mjs'), '// new\n');
    writeFileSync(join(stageDir, 'web', 'index.html'), '<h1>NEW</h1>');
    writeFileSync(join(stageDir, 'version.json'), JSON.stringify({ commit: 'newsha222', short: 'newsha2' }));
  };

  const logs = [];
  const res = await checkAndApplyUpdate(hostDir, {
    env: { AUTO_UPDATE_REPO: 'Kevinsamt/projectkamp', AUTO_UPDATE_BRANCH: 'deploy' },
    fetchImpl: fakeFetch,
    extractTarGz: fakeExtract,
    log: (m) => logs.push(m),
  });

  assert.equal(res.updated, true);
  assert.equal(res.commit, 'newsha222');
  assert.equal(readFileSync(join(hostDir, 'index.mjs'), 'utf8'), '// new\n');
  assert.equal(readFileSync(join(hostDir, 'web', 'index.html'), 'utf8'), '<h1>NEW</h1>');
  // .env dan data/ tidak tersentuh
  assert.equal(readFileSync(join(hostDir, '.env'), 'utf8'), 'WHATSAPP_BOT_NUMBER=6281233554992\n');
  assert.equal(readFileSync(join(hostDir, 'data', 'pamas-users.json'), 'utf8'), '{"users":[{"id":"u-custom"}]}');

  // Cek kedua saat commit sudah sama -> tidak unduh ulang
  const res2 = await checkAndApplyUpdate(hostDir, {
    env: { AUTO_UPDATE_REPO: 'Kevinsamt/projectkamp', AUTO_UPDATE_BRANCH: 'deploy' },
    fetchImpl: fakeFetch,
    extractTarGz: async () => {
      throw new Error('tidak boleh ekstrak ulang');
    },
    log: () => {},
  });
  assert.equal(res2.updated, false);
  assert.equal(res2.reason, 'up_to_date');
  assert.equal(existsSync(join(hostDir, 'web', 'index.html')), true);
});

test('checkAndApplyUpdate mengirim Bearer GITHUB_TOKEN dan memberi log jelas saat HTTP 404', async () => {
  const hostDir = mkdtempSync(join(tmpdir(), 'pamas-priv-'));
  const seenHeaders = [];
  const logs = [];
  const res = await checkAndApplyUpdate(hostDir, {
    env: {
      AUTO_UPDATE_REPO: 'Kevinsamt/projectkamp',
      AUTO_UPDATE_BRANCH: 'deploy',
      GITHUB_TOKEN: 'ghp_secret_test',
    },
    fetchImpl: async (_url, opts) => {
      seenHeaders.push(opts?.headers?.authorization);
      return new Response('Not Found', { status: 404 });
    },
    log: (m) => logs.push(m),
  });
  assert.equal(res.updated, false);
  assert.equal(res.reason, 'http_404');
  assert.deepEqual(seenHeaders, ['Bearer ghp_secret_test']);
  assert.match(logs.join('\n'), /Private/);

  const insecure = await checkAndApplyUpdate(hostDir, {
    env: { AUTO_UPDATE_VERSION_URL: 'http://evil.example.com/version.json' },
    fetchImpl: async () => {
      throw new Error('tidak boleh memanggil HTTP non-lokal');
    },
    log: () => {},
  });
  assert.equal(insecure.updated, false);
  assert.equal(insecure.reason, 'insecure_url');
});

test('assertAllowedUpdateHost: hanya GitHub, kecuali override sadar-risiko', () => {
  // Host GitHub resmi lolos.
  for (const url of [
    'https://raw.githubusercontent.com/o/r/deploy/version.json',
    'https://github.com/o/r/archive/refs/heads/deploy.tar.gz',
    'https://api.github.com/repos/o/r/tarball/deploy',
    'https://codeload.github.com/o/r/tar.gz/deploy',
  ]) {
    assert.doesNotThrow(() => assertAllowedUpdateHost(url, {}));
  }
  // Host penyerang ditolak (mencegah .env menunjuk ke sumber kode jahat).
  assert.throws(
    () => assertAllowedUpdateHost('https://evil.example/version.json', {}),
    /tidak diizinkan/,
  );
  assert.throws(() => assertAllowedUpdateHost('bukan-url', {}), /tidak valid/);
  // Override eksplisit untuk host internal (mis. mirror sendiri).
  assert.doesNotThrow(() =>
    assertAllowedUpdateHost('https://mirror.internal/version.json', {
      AUTO_UPDATE_ALLOW_ANY_HOST: '1',
    }),
  );
});

test('checkAndApplyUpdate menolak URL update non-GitHub', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'pamas-upd-host-'));
  await assert.rejects(
    () =>
      checkAndApplyUpdate(dir, {
        env: {
          AUTO_UPDATE_VERSION_URL: 'https://evil.example/version.json',
          AUTO_UPDATE_TARBALL_URL: 'https://evil.example/x.tar.gz',
        },
        fetchImpl: async () => {
          throw new Error('tidak boleh sampai fetch');
        },
        log: () => {},
      }),
    /tidak diizinkan/,
  );
});
