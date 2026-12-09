import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  sanitizeUserRecord,
  publicUserView,
  anonymousUserView,
  safeUserView,
} from './user_store.mjs';

test('NIK: hanya menyimpan angka, maksimal 16 digit', () => {
  const rec = sanitizeUserRecord({
    name: 'Andi',
    whatsapp: '0811000111',
    nik: '12.7102-0304 05 0006 99', // ada pemisah + kelebihan digit
  });
  assert.equal(rec.nik, '1271020304050006');
  assert.equal(rec.nik.length, 16);
});

test('NIK: kosong bila tidak diisi', () => {
  const rec = sanitizeUserRecord({ name: 'Budi', whatsapp: '0811000222' });
  assert.equal(rec.nik, '');
});

test('NIK tidak bocor ke tampilan publik / anonim', () => {
  const rec = sanitizeUserRecord({
    name: 'Citra',
    whatsapp: '0811000333',
    nik: '1271020304050006',
  });
  // Anggota lain & publik tidak boleh melihat NIK.
  assert.equal('nik' in publicUserView(rec), false);
  assert.equal('nik' in anonymousUserView(rec), false);
  // Pemilik akun / staff (safeUserView) tetap bisa melihat untuk verifikasi.
  assert.equal(safeUserView(rec).nik, '1271020304050006');
});
