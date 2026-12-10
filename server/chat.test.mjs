import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

const anggota = (id, name) => ({ id, role: 'anggota', status: 'active', name });
const staff = { id: 's-1', role: 'staff', name: 'Nadia' };

function store() {
  return new PortalDataStore({ seedDemo: false, now: () => 1_000 });
}

test('anggota memulai chat: thread menunggu CS (pending), bukan langsung open', () => {
  const p = store();
  const u = anggota('u-1', 'Andi');
  const r = p.sendUserMessage(u, 'Halo min', 'Andi');
  assert.equal(r.chat.status, 'pending');
  assert.equal(r.chat.initiatedBy, 'user');
  assert.equal(r.chat.messages.length, 1);
});

test('CS belum menerima -> staff tidak bisa membalas', () => {
  const p = store();
  p.sendUserMessage(anggota('u-1', 'Andi'), 'Halo', 'Andi');
  const blocked = p.sendStaffMessage(staff, 'u-1', 'hai');
  assert.equal(blocked.error, 'awaiting_consent');
});

test('CS menerima (ACC) -> thread open, staff boleh membalas', () => {
  const p = store();
  p.sendUserMessage(anggota('u-1', 'Andi'), 'Halo', 'Andi');
  const acc = p.respondChatRequest(staff, 'u-1', true);
  assert.equal(acc.chat.status, 'open');
  assert.equal(acc.accepted, true);
  const ok = p.sendStaffMessage(staff, 'u-1', 'Halo Andi');
  assert.equal(ok.error, undefined);
  assert.equal(ok.chat.messages.length, 2);
});

test('CS menolak -> thread rejected, staff tetap tidak bisa membalas', () => {
  const p = store();
  p.sendUserMessage(anggota('u-2', 'Budi'), 'Halo', 'Budi');
  const rej = p.respondChatRequest(staff, 'u-2', false);
  assert.equal(rej.chat.status, 'rejected');
  const blocked = p.sendStaffMessage(staff, 'u-2', 'y');
  assert.equal(blocked.error, 'awaiting_consent');
});

test('anggota mengirim lagi setelah ditolak -> kembali pending (ajukan ulang)', () => {
  const p = store();
  p.sendUserMessage(anggota('u-2', 'Budi'), 'Halo', 'Budi');
  p.respondChatRequest(staff, 'u-2', false);
  const again = p.sendUserMessage(anggota('u-2', 'Budi'), 'Mohon dibantu', 'Budi');
  assert.equal(again.chat.status, 'pending');
});

test('anggota tidak bisa menerima/menolak (hanya staff/admin)', () => {
  const p = store();
  p.sendUserMessage(anggota('u-1', 'Andi'), 'Halo', 'Andi');
  const bad = p.respondChatRequest(anggota('u-1', 'Andi'), 'u-1', true);
  assert.equal(bad.error, 'forbidden');
});

test('anggota hanya melihat thread miliknya; staff melihat semua', () => {
  const p = store();
  p.sendUserMessage(anggota('u-1', 'Andi'), 'a', 'Andi');
  p.sendUserMessage(anggota('u-2', 'Budi'), 'b', 'Budi');
  assert.equal(p.snapshotFor(staff).chats.length, 2);
  const mine = p.snapshotFor(anggota('u-1', 'Andi')).chats;
  assert.equal(mine.length, 1);
  assert.equal(mine[0].userId, 'u-1');
});

test('hitung belum dibaca: staff melihat pesan anggota sebagai unread', () => {
  const p = store();
  p.sendUserMessage(anggota('u-1', 'Andi'), 'tolong dong', 'Andi');
  const view = p.snapshotFor(staff).chats[0];
  assert.equal(view.unreadForStaff, 1);
  p.markChatRead(staff, 'u-1');
  assert.equal(p.snapshotFor(staff).chats[0].unreadForStaff, 0);
});

test('non-anggota tidak bisa pakai sendUserMessage', () => {
  const p = store();
  const r = p.sendUserMessage(staff, 'halo', 'Nadia');
  assert.equal(r.error, 'forbidden');
});
