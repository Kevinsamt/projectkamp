import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

function store() {
  const p = new PortalDataStore({ seedDemo: false, now: () => 1 });
  p.trainings = [
    { id: 'tr-1', title: 'Digital Marketing' },
    { id: 'tr-2', title: 'Public Speaking' },
  ];
  return p;
}

const anggota = (id, name) => ({ id, role: 'anggota', status: 'active', name });

test('anggota mendaftar pelatihan -> masuk snapshot miliknya', () => {
  const p = store();
  const u = anggota('u-1', 'Andi');
  const r = p.registerTraining(u, 'tr-1');
  assert.equal(r.ok, true);
  assert.deepEqual(p.snapshotFor(u).registeredTrainingIds, ['tr-1']);
});

test('pendaftaran idempoten (tidak dobel)', () => {
  const p = store();
  const u = anggota('u-1', 'Andi');
  p.registerTraining(u, 'tr-1');
  p.registerTraining(u, 'tr-1');
  assert.deepEqual(p.trainingRegistrationsByUser['u-1'], ['tr-1']);
});

test('pendaftaran dicatat ke log aktivitas (type training)', () => {
  const p = store();
  p.registerTraining(anggota('u-1', 'Andi'), 'tr-1');
  const logs = p.activityLog.filter((e) => e.type === 'training');
  assert.equal(logs.length, 1);
  assert.match(logs[0].detail, /Digital Marketing/);
});

test('pelatihan tidak ada -> not_found', () => {
  const p = store();
  assert.equal(p.registerTraining(anggota('u-1', 'Andi'), 'nope').error, 'not_found');
});

test('non-anggota tidak bisa mendaftar', () => {
  const p = store();
  assert.equal(
    p.registerTraining({ id: 's', role: 'staff', status: 'active' }, 'tr-1').error,
    'forbidden',
  );
});

test('membatalkan pendaftaran butuh alasan & menghapus dari daftar', () => {
  const p = store();
  const u = anggota('u-1', 'Andi');
  p.registerTraining(u, 'tr-1');
  // Tanpa alasan ditolak (aturan 7.3).
  assert.equal(p.withdrawTraining(u, 'tr-1').error, 'reason_required');
  const r = p.withdrawTraining(u, 'tr-1', 'jadwal bentrok');
  assert.deepEqual(r.registeredTrainingIds, []);
  assert.equal(p.snapshotFor(u).registeredTrainingIds.length, 0);
  // Pembatalan tercatat sebagai jenis pelatihan untuk panel admin.
  const c = p.cancellations[0];
  assert.equal(c.type, 'pelatihan');
  assert.equal(c.reason, 'jadwal bentrok');
  assert.equal(c.userId, 'u-1');
});

test('registeredTrainingIds hanya untuk pemiliknya', () => {
  const p = store();
  p.registerTraining(anggota('u-1', 'Andi'), 'tr-1');
  assert.equal(p.snapshotFor(anggota('u-2', 'Budi')).registeredTrainingIds.length, 0);
});
