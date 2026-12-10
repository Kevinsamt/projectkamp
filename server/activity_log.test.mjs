import { test } from 'node:test';
import assert from 'node:assert/strict';

import { PortalDataStore } from './portal_data_store.mjs';

const staff = { id: 'u-2', role: 'staff', name: 'Staff PAMAS', status: 'active' };
const admin = { id: 'u-9', role: 'admin', name: 'Admin', status: 'active' };
const anggota = { id: 'u-1', role: 'anggota', name: 'Andi', status: 'active' };

test('logActivity mencatat entri dengan waktu & akun', () => {
  const p = new PortalDataStore({ seedDemo: false, now: () => 1000 });
  p.logActivity('login', staff, 'Masuk ke aplikasi');
  assert.equal(p.activityLog.length, 1);
  const e = p.activityLog[0];
  assert.equal(e.type, 'login');
  assert.equal(e.actorName, 'Staff PAMAS');
  assert.equal(e.actorRole, 'staff');
  assert.equal(e.atMs, 1000);
  assert.ok(e.id.startsWith('log-'));
});

test('createPost otomatis mencatat log pembuatan postingan', () => {
  const p = new PortalDataStore({ seedDemo: false, now: () => 2000 });
  p.createPost(staff, { content: 'Pengumuman', category: 'pengumuman' });
  const posts = p.activityLog.filter((e) => e.type === 'post');
  assert.equal(posts.length, 1);
  assert.match(posts[0].detail, /pengumuman/i);
});

test('log hanya terlihat oleh staff/admin, bukan anggota', () => {
  const p = new PortalDataStore({ seedDemo: false, now: () => 3000 });
  p.logActivity('email', anggota, 'Mengubah email');
  assert.equal(p.snapshotFor(admin).activityLog.length, 1);
  assert.equal(p.snapshotFor(staff).activityLog.length, 1);
  assert.equal(p.snapshotFor(anggota).activityLog.length, 0);
  assert.equal(p.snapshotFor(null).activityLog.length, 0);
});

test('kejadian tambahan tercatat: apply, comment, cancel, post_delete', () => {
  const p = new PortalDataStore({ seedDemo: false, now: () => 5 });
  p.jobs = [{ id: 'job-1', title: 'Dev', company: 'PT X' }];
  p.posts = [{ id: 'post-1', authorId: 'u-9', authorName: 'Budi', comments: [], likedBy: [] }];
  const u = { id: 'u-1', role: 'anggota', name: 'Andi', status: 'active' };
  p.applyJob(u, 'job-1');
  p.addComment(u, 'post-1', 'mantap');
  p.withdrawApplication(u, 'job-1', 'sudah diterima');
  p.deletePost(staff, 'post-1');
  const types = p.activityLog.map((e) => e.type);
  assert.ok(types.includes('apply'));
  assert.ok(types.includes('comment'));
  assert.ok(types.includes('cancel'));
  assert.ok(types.includes('post_delete'));
});

test('log entri terbaru di depan dan dibatasi 1000', () => {
  const p = new PortalDataStore({ seedDemo: false, now: () => 1 });
  for (let i = 0; i < 1005; i++) p.logActivity('login', staff, `#${i}`);
  assert.equal(p.activityLog.length, 1000);
  // Entri terakhir ada di depan.
  assert.equal(p.activityLog[0].detail, '#1004');
});
