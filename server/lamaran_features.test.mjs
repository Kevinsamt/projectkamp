import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

const anggota = { id: 'u-andi', status: 'active', role: 'anggota' };
const admin = { id: 'adm', role: 'admin' };
const staff = { id: 'stf', role: 'staff' };

function storeWithJob(jobExtra = {}, clock = 1_000_000) {
  const portal = new PortalDataStore({ now: () => clock });
  portal.jobs = [
    { id: 'job-1', title: 'Developer', company: 'PT X', ...jobExtra },
  ];
  return portal;
}

test('deadline: melamar ditolak bila sudah lewat batas', () => {
  // Batas di masa lalu -> closed.
  const past = storeWithJob({ deadlineMs: 500_000 }, 1_000_000);
  assert.equal(past.applyJob(anggota, 'job-1').error, 'closed');
  assert.equal(past.allApplications().length, 0);

  // Batas di masa depan -> boleh.
  const future = storeWithJob({ deadlineMs: 2_000_000 }, 1_000_000);
  assert.ok(future.applyJob(anggota, 'job-1').application);

  // Tanpa batas (0 / tidak ada) -> selalu boleh.
  const open = storeWithJob({}, 1_000_000);
  assert.ok(open.applyJob(anggota, 'job-1').application);
});

test('addJob & updateJob membersihkan deadlineMs', () => {
  const portal = new PortalDataStore({ now: () => 10 });
  portal.addJob(admin, { id: 'j', title: 'T', company: 'C', deadlineMs: '123' });
  assert.equal(portal.jobs[0].deadlineMs, 123);

  portal.addJob(admin, { id: 'j2', title: 'T', company: 'C', deadlineMs: -5 });
  assert.equal(portal.jobs.find((j) => j.id === 'j2').deadlineMs, 0);

  portal.updateJob(admin, 'j', { deadlineMs: 'abc' });
  assert.equal(portal.jobs.find((j) => j.id === 'j').deadlineMs, 0);
});

test('surat lamaran: disimpan, diambil admin/staff, tertutup untuk anggota', () => {
  const portal = storeWithJob();
  const res = portal.applyJob(anggota, 'job-1', {
    data: 'QUJDREVG',
    name: 'surat-ptx.pdf',
    mimeType: 'application/pdf',
  });
  // Respon ke pelamar tidak membawa base64, hanya nama.
  assert.equal(res.application.coverLetterName, 'surat-ptx.pdf');
  assert.equal(res.application.coverLetter, undefined);

  // Admin bisa mengambil berkasnya.
  const got = portal.applicantCoverLetter(admin, 'u-andi', 'job-1');
  assert.equal(got.coverLetter.data, 'QUJDREVG');
  assert.equal(got.coverLetter.name, 'surat-ptx.pdf');

  // Staff juga boleh.
  assert.ok(portal.applicantCoverLetter(staff, 'u-andi', 'job-1').coverLetter);

  // Anggota biasa tidak boleh.
  assert.equal(portal.applicantCoverLetter(anggota, 'u-andi', 'job-1').error, 'forbidden');

  // Lamaran tanpa surat -> not_found saat diminta.
  const portal2 = storeWithJob();
  portal2.applyJob(anggota, 'job-1');
  assert.equal(portal2.applicantCoverLetter(admin, 'u-andi', 'job-1').error, 'not_found');
});

test('hapus postingan: hanya admin/staff, penulis (anggota) ditolak', () => {
  const portal = new PortalDataStore({ now: () => 1 });
  portal.posts = [{ id: 'p1', authorId: 'u-andi' }];

  // Penulis sendiri (anggota) TIDAK boleh menghapus.
  assert.equal(
    portal.deletePost({ id: 'u-andi', role: 'anggota' }, 'p1').error,
    'forbidden',
  );
  assert.equal(portal.posts.length, 1);

  // Staff boleh.
  assert.equal(portal.deletePost({ id: 'stf', role: 'staff' }, 'p1').ok, true);
  assert.equal(portal.posts.length, 0);

  // Admin boleh.
  portal.posts = [{ id: 'p2', authorId: 'u-budi' }];
  assert.equal(portal.deletePost({ id: 'adm', role: 'admin' }, 'p2').ok, true);
});

test('allApplications & snapshot: bawa coverLetterName, tanpa data base64', () => {
  const portal = storeWithJob();
  portal.applyJob(anggota, 'job-1', {
    data: 'QUJD',
    name: 'surat.pdf',
    mimeType: 'application/pdf',
  });

  const all = portal.allApplications();
  assert.equal(all[0].coverLetterName, 'surat.pdf');
  assert.equal(all[0].coverLetter, undefined);

  const snap = portal.snapshotFor(anggota);
  assert.equal(snap.applications[0].coverLetterName, 'surat.pdf');
  assert.equal(snap.applications[0].coverLetter, undefined);
});
