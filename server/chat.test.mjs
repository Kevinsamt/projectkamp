import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

const anggota = (id, name) => ({ id, role: 'anggota', status: 'active', name });
const staff = { id: 's-1', role: 'staff', name: 'Nadia' };

function store() {
  return new PortalDataStore({ seedDemo: false, now: () => 1_000 });
}

test('anggota memulai chat: thread open, staff bisa membalas', () => {
  const p = store();
  const u = anggota('u-1', 'Andi');
  const r = p.sendUserMessage(u, 'Halo min', 'Andi');
  assert.equal(r.chat.status, 'open');
  assert.equal(r.chat.messages.length, 1);
  const reply = p.sendStaffMessage(staff, 'u-1', 'Halo Andi');
  assert.equal(reply.error, undefined);
  assert.equal(reply.chat.messages.length, 2);
});

test('staff tidak bisa chat tanpa persetujuan anggota', () => {
  const p = store();
  const req = p.requestChat(staff, 'u-2', 'verifikasi', 'Budi');
  assert.equal(req.chat.status, 'pending');
  assert.equal(req.chat.initiatedBy, 'staff');
  const blocked = p.sendStaffMessage(staff, 'u-2', 'hai');
  assert.equal(blocked.error, 'awaiting_consent');
});

test('anggota ACC permintaan staff -> staff boleh chat', () => {
  const p = store();
  p.requestChat(staff, 'u-2', 'verifikasi', 'Budi');
  const acc = p.respondChatRequest(anggota('u-2', 'Budi'), true);
  assert.equal(acc.chat.status, 'open');
  const ok = p.sendStaffMessage(staff, 'u-2', 'hai budi');
  assert.equal(ok.error, undefined);
});

test('anggota menolak -> staff tetap tidak bisa chat', () => {
  const p = store();
  p.requestChat(staff, 'u-3', 'x', 'Citra');
  const rej = p.respondChatRequest(anggota('u-3', 'Citra'), false);
  assert.equal(rej.chat.status, 'rejected');
  const blocked = p.sendStaffMessage(staff, 'u-3', 'y');
  assert.equal(blocked.error, 'awaiting_consent');
});

test('anggota mengirim pesan membuka kembali thread yang ditolak', () => {
  const p = store();
  p.requestChat(staff, 'u-3', 'x', 'Citra');
  p.respondChatRequest(anggota('u-3', 'Citra'), false);
  const reopen = p.sendUserMessage(anggota('u-3', 'Citra'), 'Oke lanjut', 'Citra');
  assert.equal(reopen.chat.status, 'open');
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
