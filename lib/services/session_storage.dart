import 'dart:convert';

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
    'user': user.toJson(),
  };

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
  Future<StoredSession?> load();
  Future<void> save(StoredSession session);
  Future<void> clear();
}

/// Disimpan lewat shared_preferences (localStorage di web).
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
