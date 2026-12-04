import {
  randomBytes,
  scryptSync,
  timingSafeEqual,
} from 'node:crypto';
import {
  existsSync,
  mkdirSync,
  readFileSync,
  renameSync,
  writeFileSync,
} from 'node:fs';
import { dirname } from 'node:path';
import { normalizePhone } from './otp_core.mjs';

const SEED_ACCOUNTS = [
  {
    id: 'u-staff',
    name: 'Nadia Putri',
    email: 'nadia.staff@gmail.com',
    phone: '6281200000002',
    role: 'staff',
    status: 'active',
  },
  {
    id: 'u-andi',
    name: 'Andi Pratama',
    email: 'andi@example.com',
    phone: '6281234567890',
    role: 'member',
    status: 'active',
  },
  {
    id: 'u-sari',
    name: 'Sari Lubis',
    email: 'sari.lubis@gmail.com',
    phone: '6281298765432',
    role: 'member',
    status: 'active',
  },
  {
    id: 'u-rizky',
    name: 'Rizky Ramadhan',
    email: 'rizky.ramadhan@gmail.com',
    phone: '6281377788899',
    role: 'member',
    status: 'pending',
  },
];

const PASSWORD_BYTES = 64;

function normalizedEmail(value) {
  return String(value ?? '').trim().toLowerCase();
}

function publicAccount(account) {
  return {
    id: account.id,
    name: account.name,
    email: account.email,
    phone: account.phone,
    role: account.role,
    status: account.status,
    profile: account.profile ?? {},
  };
}

export class AccountStore {
  constructor(filePath) {
    this.filePath = filePath;
    this.accounts = new Map();
    this.adminPhones = new Map();
    this.#load();
    this.#seedAccounts();
  }

  #load() {
    if (!this.filePath || !existsSync(this.filePath)) return;
    let data;
    try {
      data = JSON.parse(readFileSync(this.filePath, 'utf8'));
    } catch (error) {
      throw new Error(`Account store tidak valid: ${error.message}`);
    }
    if (data.version !== 1 || !Array.isArray(data.accounts)) {
      throw new Error('Versi account store tidak didukung.');
    }
    for (const account of data.accounts) {
      this.accounts.set(account.id, account);
    }
    for (const [email, phone] of Object.entries(data.adminPhones ?? {})) {
      this.adminPhones.set(email, phone);
    }
  }

  #seedAccounts() {
    let changed = false;
    for (const seed of SEED_ACCOUNTS) {
      if (this.#byEmail(seed.email) || this.#byPhone(seed.phone)) continue;
      this.accounts.set(seed.id, {
        ...seed,
        salt: null,
        passwordHash: null,
        profile: {},
      });
      changed = true;
    }
    if (changed) this.#save();
  }

  #save() {
    if (!this.filePath) return;
    mkdirSync(dirname(this.filePath), { recursive: true });
    const temporaryPath = `${this.filePath}.${process.pid}.tmp`;
    const adminPhones = Object.fromEntries(this.adminPhones);
    writeFileSync(
      temporaryPath,
      JSON.stringify({
        version: 1,
        accounts: [...this.accounts.values()],
        adminPhones,
      }),
      { mode: 0o600 },
    );
    renameSync(temporaryPath, this.filePath);
  }

  #byEmail(email) {
    const normalized = normalizedEmail(email);
    return [...this.accounts.values()].find((account) => account.email === normalized);
  }

  #byPhone(phone) {
    const normalized = normalizePhone(phone);
    return normalized
      ? [...this.accounts.values()].find((account) => account.phone === normalized)
      : undefined;
  }

  #setPassword(account, password) {
    const salt = randomBytes(16).toString('hex');
    account.salt = salt;
    account.passwordHash = scryptSync(password, salt, PASSWORD_BYTES).toString('hex');
  }

  getAccount(identifier) {
    const value = String(identifier ?? '').trim();
    const byId = this.accounts.get(value);
    if (byId) return publicAccount(byId);
    const account = value.includes('@')
      ? this.#byEmail(value)
      : this.#byPhone(value);
    return account ? publicAccount(account) : null;
  }

  authenticate(identifier, password) {
    if (String(password ?? '').length > 256) return { status: 'invalid' };
    const account = this.getAccount(identifier);
    if (!account) return { status: 'invalid' };
    const stored = this.accounts.get(account.id);
    if (!stored.passwordHash || !stored.salt) {
      return { status: 'password_not_set', account };
    }
    const actual = scryptSync(String(password ?? ''), stored.salt, PASSWORD_BYTES);
    const expected = Buffer.from(stored.passwordHash, 'hex');
    if (
      actual.length !== expected.length ||
      !timingSafeEqual(actual, expected)
    ) {
      return { status: 'invalid' };
    }
    return { status: 'success', account };
  }

  setPassword({ email, phone, password }) {
    const normalized = normalizedEmail(email);
    const normalizedPhone = normalizePhone(phone);
    if (
      !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(normalized) ||
      !normalizedPhone ||
      String(password ?? '').length < 8 ||
      String(password).length > 256
    ) {
      return { status: 'invalid_input' };
    }
    const byEmail = this.#byEmail(normalized);
    const byPhone = this.#byPhone(normalizedPhone);
    if (byEmail && byEmail !== byPhone) return { status: 'contact_mismatch' };
    if (byPhone && byPhone !== byEmail) return { status: 'contact_mismatch' };

    let account = byEmail ?? byPhone;
    if (!account) return { status: 'not_found' };
    this.#setPassword(account, String(password));
    this.#save();
    return { status: 'success', account: publicAccount(account) };
  }

  registerMember({ email, phone, password, name, profile = {} }) {
    const normalized = normalizedEmail(email);
    const normalizedPhone = normalizePhone(phone);
    if (
      !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(normalized) ||
      !normalizedPhone ||
      String(password ?? '').length < 8 ||
      String(password).length > 256 ||
      !String(name ?? '').trim()
    ) {
      return { status: 'invalid_input' };
    }
    if (this.#byEmail(normalized) || this.#byPhone(normalizedPhone)) {
      return { status: 'contact_taken' };
    }
    const account = {
      id: `u-${randomBytes(12).toString('hex')}`,
      name: String(name).trim(),
      email: normalized,
      phone: normalizedPhone,
      role: 'member',
      status: 'pending',
      profile:
        profile && typeof profile === 'object' && !Array.isArray(profile)
          ? profile
          : {},
    };
    this.#setPassword(account, String(password));
    this.accounts.set(account.id, account);
    this.#save();
    return { status: 'success', account: publicAccount(account) };
  }

  getAdminPhone(email) {
    return this.adminPhones.get(normalizedEmail(email)) ?? '';
  }

  setAdminPhone(email, phone) {
    const normalized = normalizedEmail(email);
    const normalizedPhone = normalizePhone(phone);
    if (!normalized || !normalizedPhone) return false;
    this.adminPhones.set(normalized, normalizedPhone);
    this.#save();
    return true;
  }
}
