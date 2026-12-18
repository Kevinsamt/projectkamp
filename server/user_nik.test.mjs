import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  UserStore,
  isProfileComplete,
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

test('studyStatus sedangKuliah / sudahTamat dan kunci profil saat sudah lengkap', () => {
  const store = new UserStore({ initialUsers: [] });
  const reg = store.registerMember({
    name: 'Bima Putra',
    email: 'bima@gmail.com',
    whatsapp: '081122334455',
    password: 'Password123',
    gender: 'lakiLaki',
    birthPlace: '', // sengaja belum lengkap
    birthDate: '',
    city: 'Medan',
    university: 'USU',
    educationLevel: 'S1',
    major: 'Ilmu Komputer',
    studyStatus: 'sedangKuliah',
    graduationYear: '',
  });
  assert.ok(reg.user);
  assert.equal(reg.user.studyStatus, 'sedangKuliah');
  assert.equal(isProfileComplete(reg.user), false);

  // Profil belum lengkap: anggota bisa melengkapi data diri & pendidikan.
  const completeRes = store.updateSelf(store.findById(reg.user.id), {
    birthPlace: 'Binjai',
    birthDate: '2003-04-10T00:00:00.000',
    studyStatus: 'sedangKuliah',
  });
  assert.equal(completeRes.user.birthPlace, 'Binjai');
  assert.equal(isProfileComplete(completeRes.user), true);

  // Setelah lengkap: field identitas & pendidikan terkunci.
  const lockedAttempt = store.updateSelf(store.findById(reg.user.id), {
    name: 'Nama Diganti',
    university: 'Kampus Lain',
    summary: 'Siap magang',
  });
  assert.equal(lockedAttempt.user.name, 'Bima Putra');
  assert.equal(lockedAttempt.user.university, 'USU');
  assert.equal(lockedAttempt.user.summary, 'Siap magang');
});
