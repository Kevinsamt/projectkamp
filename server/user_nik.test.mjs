import { test } from 'node:test';
import assert from 'node:assert/strict';

import { createApp } from './index.mjs';
import { PortalDataStore } from './portal_data_store.mjs';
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

test('PATCH /api/users/:id menerima avatar besar (>16KB) dan menjaga data dokumen anggota', async () => {
  const users = new UserStore({
    initialUsers: [
      {
        id: 'u-admin',
        name: 'Admin PAMAS',
        email: 'admin@pamas.id',
        whatsapp: '628110000001',
        role: 'admin',
        status: 'active',
      },
      {
        id: 'u-m1',
        name: 'Anggota Lama',
        email: 'm1@gmail.com',
        whatsapp: '628110000002',
        role: 'anggota',
        status: 'active',
        avatarData: 'A'.repeat(40_000),
        documents: [
          {
            id: 'doc-1',
            kind: 'cv',
            title: 'CV PDF',
            fileName: 'cv.pdf',
            mimeType: 'application/pdf',
            data: 'JVBERi0xLjQK',
          },
        ],
      },
    ],
  });
  const app = createApp(
    {
      botNumber: '628120000000',
      keywords: ['PAMAS'],
      webhookSecret: 'test-secret-12345',
    },
    { userStore: users },
  );
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  try {
    const { port } = server.address();
    const { token } = users.issueSession('u-admin');
    const payload = {
      ...safeUserView(users.findById('u-m1')),
      name: 'Anggota Diubah Admin',
      university: 'Universitas Sumatera Utara',
      studyStatus: 'sedangKuliah',
    };
    const res = await fetch(`http://127.0.0.1:${port}/api/users/u-m1`, {
      method: 'PATCH',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${token}`,
      },
      body: JSON.stringify(payload),
    });
    assert.equal(res.status, 200);
    const out = await res.json();
    assert.equal(out.user.name, 'Anggota Diubah Admin');
    assert.equal(out.user.university, 'Universitas Sumatera Utara');
    assert.equal(out.user.studyStatus, 'sedangKuliah');
    // Data file dokumen milik anggota tetap terjaga di store.
    assert.equal(users.findById('u-m1').documents[0].data, 'JVBERi0xLjQK');
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});

test('snapshotFor(null) mengirim kabar Beranda publik namun tetap menyembunyikan portal untuk pendaftar menunggu ACC', () => {
  const portal = new PortalDataStore();
  portal.posts.push({ id: 'p-1', authorId: 'u-1', authorName: 'Andi', content: 'Halo PAMAS' });
  const guestSnap = portal.snapshotFor(null);
  assert.equal(guestSnap.posts.length, 1);
  assert.equal(guestSnap.jobs.length, 0);

  const awaitingSnap = portal.snapshotFor(null, { allowPublicFeed: false });
  assert.equal(awaitingSnap.posts.length, 0);
  assert.equal(awaitingSnap.jobs.length, 0);
});
