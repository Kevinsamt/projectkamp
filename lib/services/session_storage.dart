import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:sambung_app/models/portal_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sesi login yang disimpan di perangkat agar pengguna tidak perlu login
/// ulang setiap membuka aplikasi.
///
/// - Web: [expiresAt] 24 jam setelah login (keamanan), lalu wajib login ulang.
/// - Aplikasi HP: [expiresAt] kosong, berlaku sampai pengguna menekan Keluar
///   (supaya notifikasi push tetap sampai).
class StoredSession {
  const StoredSession({
    required this.token,
    required this.user,
    this.expiresAt,
  });

  final String token;
  final PortalUser user;
  final DateTime? expiresAt;

  bool isExpired(DateTime now) =>
      expiresAt != null && !now.isBefore(expiresAt!);

  Map<String, dynamic> toJson() => {
    'token': token,
    'expiresAt': expiresAt?.millisecondsSinceEpoch,
    'user': _compactUserJson(user),
  };

  /// Simpan salinan profil yang ringkas ke localStorage/SecureStorage agar
  /// tidak melebihi kuota penyimpanan web (foto & berkas dimuat ulang saat `/api/auth/me`).
  static Map<String, dynamic> _compactUserJson(PortalUser user) {
    final json = user.toJson();
    final avatar = json['avatarData'];
    if (avatar is String && avatar.length > 32 * 1024) {
      json.remove('avatarData');
    }
    final docs = json['documents'];
    if (docs is List) {
      json['documents'] = [
        for (final d in docs)
          if (d is Map<String, dynamic>)
            Map<String, dynamic>.from(d)..remove('data'),
      ];
    }
    return json;
  }

  static StoredSession? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final token = raw['token'];
    final user = raw['user'];
    final expires = raw['expiresAt'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      return null;
    }
    return StoredSession(
      token: token,
      user: PortalUser.fromJson(user),
      expiresAt: expires is int
          ? DateTime.fromMillisecondsSinceEpoch(expires)
          : null,
    );
  }
}

abstract class SessionStorage {
  /// HP: [SecureSessionStorage] (Android Keystore / iOS Keychain).
  /// Web: [SharedPrefsSessionStorage] (localStorage, sesi tetap 24 jam).
  factory SessionStorage.platformDefault() =>
      kIsWeb ? SharedPrefsSessionStorage() : SecureSessionStorage();

  Future<StoredSession?> load();
  Future<void> save(StoredSession session);
  Future<void> clear();
}

/// Token sesi di HP disimpan terenkripsi lewat Android Keystore / iOS
/// Keychain, tidak sebagai teks biasa di SharedPreferences.
class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'pamas.session';
  final FlutterSecureStorage _storage;

  @override
  Future<StoredSession?> load() async {
    await _dropLegacyPrefs();
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return StoredSession.fromJson(jsonDecode(raw));
    } on FormatException {
      await _storage.delete(key: _key);
      return null;
    }
  }

  @override
  Future<void> save(StoredSession session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);

  /// Versi uji sebelumnya menyimpan token di SharedPreferences (teks biasa);
  /// hapus agar tidak tertinggal di perangkat.
  Future<void> _dropLegacyPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(SharedPrefsSessionStorage._key);
    } on Object {
      // Abaikan: tidak ada data lama.
    }
  }
}

/// Disimpan lewat shared_preferences: dipakai di web (localStorage).
class SharedPrefsSessionStorage implements SessionStorage {
  static const _key = 'pamas.session';

  @override
  Future<StoredSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return StoredSession.fromJson(jsonDecode(raw));
    } on FormatException {
      await prefs.remove(_key);
      return null;
    }
  }

  @override
  Future<void> save(StoredSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(session.toJson()));
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// Untuk test: sesi hanya di memori.
class MemorySessionStorage implements SessionStorage {
  StoredSession? session;

  @override
  Future<StoredSession?> load() async => session;

  @override
  Future<void> save(StoredSession session) async => this.session = session;

  @override
  Future<void> clear() async => session = null;
}
