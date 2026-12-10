import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

function storeWithApplication() {
  const p = new PortalDataStore({ seedDemo: false, now: () => 5_000 });
  p.applicationsByUser['u-1'] = [
    {
      job: { id: 'job-1', title: 'Developer', company: 'PT X' },
      status: 'Terkirim',
      appliedAtMs: 5_000,
    },
  ];
  return p;
}

const anggota = { id: 'u-1', role: 'anggota', status: 'active', name: 'Andi' };

test('pembatalan wajib menyertakan alasan', () => {
  const p = storeWithApplication();
  const r = p.withdrawApplication(anggota, 'job-1', '   ');
  assert.equal(r.error, 'reason_required');
  // Lamaran tidak terhapus bila alasan kosong.
  assert.equal(p.applicationsByUser['u-1'].length, 1);
});

test('pembatalan dengan alasan: tersimpan + masuk daftar admin', () => {
  const p = storeWithApplication();
  const r = p.withdrawApplication(anggota, 'job-1', 'Diterima di tempat lain');
  assert.equal(r.ok, true);
  assert.equal(p.applicationsByUser['u-1'].length, 0);
  assert.equal(p.cancellations.length, 1);
  assert.equal(p.cancellations[0].reason, 'Diterima di tempat lain');
  assert.equal(p.cancellations[0].jobTitle, 'Developer');
  assert.equal(p.cancellations[0].userName, 'Andi');
});

test('daftar pembatalan hanya untuk staff/admin', () => {
  const p = storeWithApplication();
  p.withdrawApplication(anggota, 'job-1', 'alasan x');
  assert.equal(p.snapshotFor({ role: 'admin' }).cancellations.length, 1);
  assert.equal(p.snapshotFor({ role: 'staff' }).cancellations.length, 1);
  assert.equal(p.snapshotFor(anggota).cancellations.length, 0);
});

test('non-anggota tidak bisa withdraw', () => {
  const p = storeWithApplication();
  const r = p.withdrawApplication({ role: 'staff', id: 's' }, 'job-1', 'x');
  assert.equal(r.error, 'forbidden');
});
