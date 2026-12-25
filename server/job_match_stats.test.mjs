import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';

import { createApp } from './index.mjs';
import {
  PortalDataStore,
  jobMatchesUser,
  sanitizeJobCriteria,
} from './portal_data_store.mjs';
import { DEMO_USERS, UserStore } from './user_store.mjs';

const CONFIG = {
  port: 0,
  host: '127.0.0.1',
  allowedOrigins: ['https://pamas.example'],
  botNumber: '6281200000000',
  webhookSecret: 'x'.repeat(40),
  keywords: ['PAMAS'],
};

const admin = { id: 'adm', role: 'admin' };
const andi = { id: 'u-andi', role: 'anggota', status: 'active', educationLevel: 'S1', major: 'Teknik Informatika' };
const sari = { id: 'u-sari', role: 'anggota', status: 'active', educationLevel: 'S1', major: 'Manajemen' };

test('syarat utama lowongan dibersihkan: jenjang valid, jurusan unik & "Semua jurusan" diabaikan', () => {
  assert.deepEqual(
    sanitizeJobCriteria({ minEducation: 'S1', majors: [' Informatika ', 'informatika', 'Semua Jurusan', '', 'Sistem Informasi'] }),
    { minEducation: 'S1', majors: ['Informatika', 'Sistem Informasi'] },
  );
  assert.deepEqual(sanitizeJobCriteria({ minEducation: 'SD', majors: 'x' }), { minEducation: '', majors: [] });
  const portal = new PortalDataStore({ now: () => 1 });
  portal.addJob(admin, { id: 'j', title: 'T', company: 'C', minEducation: 'S9', majors: ['A', 'a'] });
  assert.equal(portal.jobs[0].minEducation, '');
  assert.deepEqual(portal.jobs[0].majors, ['A']);
  portal.updateJob(admin, 'j', { minEducation: 'D3' });
  assert.equal(portal.jobs[0].minEducation, 'D3');
  assert.deepEqual(portal.jobs[0].majors, ['A']);
});

test('pencocokan profil: jenjang minimal (D4 setara S1) & jurusan mirip', () => {
  const job = { minEducation: 'S1', majors: ['Informatika', 'Sistem Informasi'] };
  assert.deepEqual(jobMatchesUser(job, andi), { hasCriteria: true, match: true, missing: [] });
  assert.deepEqual(jobMatchesUser(job, sari).missing, ['major']);
  assert.deepEqual(jobMatchesUser(job, { educationLevel: 'D3', major: 'Informatika' }).missing, ['education']);
  assert.equal(jobMatchesUser(job, { educationLevel: 'D4', major: 'Teknik Informatika' }).match, true);
  assert.equal(jobMatchesUser({ minEducation: 'D3' }, { educationLevel: 'S2', major: '' }).match, true);
  // Tanpa syarat -> tidak ada label cocok.
  assert.deepEqual(jobMatchesUser({}, andi), { hasCriteria: false, match: false, missing: [] });
});

test('statistik lowongan: dilihat unik per anggota, disimpan, pelamar per tahap', () => {
  const portal = new PortalDataStore({ now: () => 1_000 });
  portal.jobs = [{ id: 'job-1', title: 'Dev', company: 'PT X' }, { id: 'job-2', title: 'QA', company: 'PT Y' }];
  assert.equal(portal.recordJobView(andi, 'job-1').counted, true);
  assert.equal(portal.recordJobView(andi, 'job-1').counted, false);
  assert.equal(portal.recordJobView(sari, 'job-1').counted, true);
  assert.equal(portal.recordJobView(admin, 'job-1').error, 'forbidden');
  assert.equal(portal.recordJobView(andi, 'nope').error, 'not_found');
  portal.toggleSave(andi, 'job-1');
  portal.applyJob(andi, 'job-1');
  portal.applyJob(sari, 'job-1');
  portal.updateMyApplicationStatus(sari, 'job-1', 'Wawancara');

  assert.equal(portal.jobStats(andi).error, 'forbidden');
  const { stats } = portal.jobStats(admin, { eligibleFor: () => 7 });
  const s1 = stats.find((s) => s.jobId === 'job-1');
  assert.equal(s1.views, 2);
  assert.equal(s1.saves, 1);
  assert.equal(s1.applicants, 2);
  assert.equal(s1.stages.Terkirim, 1);
  assert.equal(s1.stages.Wawancara, 1);
  assert.equal(s1.eligible, 7);
  assert.equal(stats.find((s) => s.jobId === 'job-2').views, 0);
  portal.deleteJob(admin, 'job-1');
  assert.equal(portal.jobViewsByJob['job-1'], undefined);
});

test('HTTP: lowongan baru memberi notifikasi "cocok" ke anggota yang sesuai, statistik hanya untuk staff', async () => {
  const users = new UserStore({ initialUsers: DEMO_USERS.map((u) => ({ ...u })) });
  const portal = new PortalDataStore({});
  portal.jobs = [];
  const staffToken = users.issueSession('u-staff').token;
  const andiToken = users.issueSession('u-andi').token;
  const server = createApp(CONFIG, { userStore: users, portalStore: portal });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = (method, path, token, body) =>
    fetch(`${base}${path}`, {
      method,
      headers: { ...(body ? { 'content-type': 'application/json' } : {}), authorization: `Bearer ${token}` },
      body: body ? JSON.stringify(body) : undefined,
    });
  try {
    let res = await call('POST', '/api/jobs', staffToken, {
      title: 'Backend Developer',
      company: 'PT Maju',
      minEducation: 'S1',
      majors: ['Informatika'],
    });
    assert.equal(res.status, 201);
    const { job } = await res.json();
    assert.equal(job.minEducation, 'S1');

    const forUser = (uid) => portal.notifications.filter((n) => n.userId === uid && n.jobId === job.id);
    assert.match(forUser('u-andi')[0].message, /^Lowongan cocok untukmu: Backend Developer di PT Maju/);
    assert.equal(forUser('u-sari')[0].message, 'Lowongan baru: Backend Developer di PT Maju.');
    assert.equal(forUser('u-rizky').length, 0); // belum di-ACC

    res = await call('POST', `/api/jobs/${job.id}/view`, andiToken);
    assert.equal(res.status, 200);
    assert.equal((await res.json()).counted, true);
    assert.equal((await (await call('POST', `/api/jobs/${job.id}/view`, staffToken)).json()).counted, false);

    assert.equal((await call('GET', '/api/jobs/stats', andiToken)).status, 403);
    res = await call('GET', '/api/jobs/stats', staffToken);
    assert.equal(res.status, 200);
    const stat = (await res.json()).stats.find((s) => s.jobId === job.id);
    assert.equal(stat.views, 1);
    assert.equal(stat.eligible, 1);
  } finally {
    server.close();
  }
});
