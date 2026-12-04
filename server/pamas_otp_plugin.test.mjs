// Jalankan: node --test server/pamas_otp_plugin.test.mjs
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  commandFromMessage,
  convertLidToJid,
  numberFromJid,
  resolveSenderNumber,
} from './whatsapp-bot/pamas-otp.js';

test('commandFromMessage hanya menerima PAMAS (tidak menerima LOGIN/RESET/REGISTER)', () => {
  assert.equal(commandFromMessage('PAMAS'), 'PAMAS');
  assert.equal(commandFromMessage('pamas'), 'PAMAS');
  assert.equal(commandFromMessage('.pamas!'), 'PAMAS');
  assert.equal(commandFromMessage('LOGIN'), null);
  assert.equal(commandFromMessage('MASUK'), null);
  assert.equal(commandFromMessage('REGISTER'), null);
  assert.equal(commandFromMessage('DAFTAR'), null);
  assert.equal(commandFromMessage('RESET'), null);
});

test('numberFromJid menormalisasi JID standar + device suffix dan menolak @lid', () => {
  assert.equal(numberFromJid('6281234567890@s.whatsapp.net'), '6281234567890');
  assert.equal(numberFromJid('6281234567890:12@s.whatsapp.net'), '6281234567890');
  assert.equal(numberFromJid('081234567890@c.us'), '6281234567890');
  assert.equal(numberFromJid('20590000000074@lid'), null);
});

test('convertLidToJid & resolveSenderNumber auto convert @lid ke JID lewat berbagai sumber', async () => {
  // 1. Dari signalRepository.lidMapping.getPNForLID (dengan :device stripped fallback).
  const connLidMap = {
    signalRepository: {
      lidMapping: {
        async getPNForLID(lid) {
          return lid === '20590000000074@lid' ? '6281234567890:4@s.whatsapp.net' : null;
        },
      },
    },
  };
  assert.equal(
    await convertLidToJid('20590000000074:2@lid', { conn: connLidMap }),
    '6281234567890@s.whatsapp.net',
  );
  assert.equal(
    await resolveSenderNumber({ sender: '20590000000074:2@lid' }, connLidMap),
    '6281234567890',
  );

  // 2. Dari conn.contacts / conn.getJidFromLid / remoteJidAlt.
  const connContacts = {
    contacts: {
      '20591111222233@lid': { id: '20591111222233@lid', pn: '081399998888@s.whatsapp.net' },
    },
  };
  assert.equal(
    await resolveSenderNumber({ key: { remoteJid: '20591111222233@lid' } }, connContacts),
    '6281399998888',
  );

  const connHelper = {
    getJidFromLid(lid) {
      return lid === '20594444555566@lid' ? '6281277776666@s.whatsapp.net' : null;
    },
  };
  assert.equal(
    await resolveSenderNumber({ sender: '20594444555566@lid' }, connHelper),
    '6281277776666',
  );

  assert.equal(
    await resolveSenderNumber(
      { sender: '20590000000074@lid', key: { remoteJidAlt: '6281298765432@s.whatsapp.net' } },
      {},
    ),
    '6281298765432',
  );
});
