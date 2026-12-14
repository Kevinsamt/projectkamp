import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Dashboard aktivitas sistem untuk staff/admin (#7.2).
///
/// Menampilkan ringkasan pergerakan pengguna (masuk/keluar), rincian per
/// tanggal, lalu daftar aktivitas semua pengguna lengkap dengan waktu & akun
/// yang melakukannya — bisa dicari dan difilter.
class AdminLogsPage extends StatefulWidget {
  const AdminLogsPage({super.key});

  @override
  State<AdminLogsPage> createState() => _AdminLogsPageState();
}

class _AdminLogsPageState extends State<AdminLogsPage> {
  String _filter = 'all';
  final _search = TextEditingController();

  static const _filters = <String, String>{
    'all': 'Semua',
    'login': 'Login',
    'logout': 'Logout',
    'password': 'Kata sandi',
    'whatsapp': 'WhatsApp',
    'email': 'Email',
    'post': 'Postingan',
    'post_delete': 'Hapus post',
    'comment': 'Komentar',
    'apply': 'Lamaran',
    'cancel': 'Batal lamar',
    'training': 'Pelatihan',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PortalScope.read(context).refreshPortalFromServer();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static DateTime? _dateOf(int ms) =>
      ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final all = store.activityLog;

    // --- Ringkasan keseluruhan (tidak terpengaruh pencarian/filter) ---
    final loginCount = all.where((e) => e.type == 'login').length;
    final logoutCount = all.where((e) => e.type == 'logout').length;
    final activeUsers = all.map((e) => e.actorName).toSet().length;

    // Pergerakan masuk/keluar per tanggal (maks 7 hari terakhir yang ada).
    final movement = <String, ({int masuk, int keluar, int order})>{};
    for (final e in all) {
      if (e.type != 'login' && e.type != 'logout') continue;
      final d = _dateOf(e.atMs);
      if (d == null) continue;
      final key = formatDate(d);
      final order = d.year * 10000 + d.month * 100 + d.day;
      final cur = movement[key] ?? (masuk: 0, keluar: 0, order: order);
      movement[key] = (
        masuk: cur.masuk + (e.type == 'login' ? 1 : 0),
        keluar: cur.keluar + (e.type == 'logout' ? 1 : 0),
        order: order,
      );
    }
    final movementRows =
        movement.entries.toList()
          ..sort((a, b) => b.value.order.compareTo(a.value.order));
    final topMovement = movementRows.take(7).toList();
    final maxMove = topMovement.fold<int>(
      1,
      (m, e) => [m, e.value.masuk, e.value.keluar].reduce((a, b) => a > b ? a : b),
    );

    // --- Daftar aktivitas (dengan pencarian + filter) ---
    final query = _search.text.trim().toLowerCase();
    final items = all.where((e) {
      if (_filter != 'all' && e.type != _filter) return false;
      if (query.isEmpty) return true;
      final label = _filters[e.type] ?? '';
      return e.detail.toLowerCase().contains(query) ||
          e.actorName.toLowerCase().contains(query) ||
          e.actorRole.toLowerCase().contains(query) ||
          label.toLowerCase().contains(query);
    }).toList();

    // Kelompokkan daftar per tanggal (urutan input sudah terbaru dulu).
    final feed = <Object>[];
    String? lastDate;
    for (final e in items) {
      final d = _dateOf(e.atMs);
      final dateLabel = d == null ? 'Tanpa tanggal' : formatDate(d);
      if (dateLabel != lastDate) {
        feed.add(dateLabel);
        lastDate = dateLabel;
      }
      feed.add(e);
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Dashboard Log Aktivitas', style: headingStyle(17)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          // KPI ringkas.
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Total aktivitas',
                  value: '${all.length}',
                  icon: Icons.history_rounded,
                  color: AppColors.brand,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  label: 'Pengguna aktif',
                  value: '$activeUsers',
                  icon: Icons.groups_rounded,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Masuk (login)',
                  value: '$loginCount',
                  icon: Icons.login_rounded,
                  color: AppColors.emerald,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatCard(
                  label: 'Keluar (logout)',
                  value: '$logoutCount',
                  icon: Icons.logout_rounded,
                  color: AppColors.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Pergerakan masuk/keluar per tanggal.
          Text('Pergerakan keluar-masuk per tanggal', style: headingStyle(14.5)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: topMovement.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'Belum ada aktivitas masuk/keluar.',
                      style: bodyMutedStyle(size: 12.5),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < topMovement.length; i++) ...[
                        if (i > 0)
                          const Divider(height: 1, color: AppColors.divider),
                        _MovementRow(
                          dateLabel: topMovement[i].key,
                          masuk: topMovement[i].value.masuk,
                          keluar: topMovement[i].value.keluar,
                          maxValue: maxMove,
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 18),

          // Riwayat + pencarian + filter.
          Text('Riwayat aktivitas', style: headingStyle(14.5)),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Cari aktivitas, nama akun, atau jenis...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(_search.clear),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _filter == entry.key,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _filter == entry.key
                            ? Colors.white
                            : AppColors.textPrimary,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) => setState(() => _filter = entry.key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (feed.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  query.isEmpty && _filter == 'all'
                      ? 'Belum ada aktivitas tercatat.'
                      : 'Tidak ada aktivitas yang cocok.',
                  style: bodyMutedStyle(size: 13),
                ),
              ),
            )
          else
            for (final row in feed)
              if (row is String)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 10, 2, 6),
                  child: Text(
                    row,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                    ),
                  ),
                )
              else if (row is ActivityLogEntry)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _LogRow(entry: row),
                ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: color),
              ),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(label, style: bodyMutedStyle(size: 12)),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({
    required this.dateLabel,
    required this.masuk,
    required this.keluar,
    required this.maxValue,
  });

  final String dateLabel;
  final int masuk;
  final int keluar;
  final int maxValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dateLabel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _MoveTag(
                icon: Icons.login_rounded,
                label: '$masuk masuk',
                color: AppColors.emerald,
              ),
              const SizedBox(width: 8),
              _MoveTag(
                icon: Icons.logout_rounded,
                label: '$keluar keluar',
                color: AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _MiniBar(value: masuk, maxValue: maxValue, color: AppColors.emerald),
          const SizedBox(height: 4),
          _MiniBar(value: keluar, maxValue: maxValue, color: AppColors.amber),
        ],
      ),
    );
  }
}

class _MoveTag extends StatelessWidget {
  const _MoveTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _MiniBar extends StatelessWidget {
  const _MiniBar({
    required this.value,
    required this.maxValue,
    required this.color,
  });

  final int value;
  final int maxValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final frac = maxValue <= 0 ? 0.0 : (value / maxValue).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: frac,
        minHeight: 6,
        backgroundColor: AppColors.surfaceMuted,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});

  final ActivityLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _iconFor(entry.type);
    final d = entry.atMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(entry.atMs)
        : null;
    final time = d == null
        ? entry.createdAgo
        : '${_AdminLogsPageState._two(d.hour)}.${_AdminLogsPageState._two(d.minute)}';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.detail.isEmpty ? entry.type : entry.detail,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.actorName}'
                  '${entry.actorRole.isNotEmpty ? ' · ${entry.actorRole}' : ''}',
                  style: bodyMutedStyle(size: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(time, style: bodyMutedStyle(size: 11)),
        ],
      ),
    );
  }

  (IconData, Color) _iconFor(String type) {
    switch (type) {
      case 'login':
        return (Icons.login_rounded, AppColors.emerald);
      case 'logout':
        return (Icons.logout_rounded, AppColors.textMuted);
      case 'comment':
        return (Icons.mode_comment_rounded, AppColors.blue);
      case 'apply':
        return (Icons.send_rounded, AppColors.brand);
      case 'cancel':
        return (Icons.cancel_schedule_send_rounded, AppColors.amber);
      case 'post_delete':
        return (Icons.delete_rounded, AppColors.danger);
      case 'password':
        return (Icons.key_rounded, AppColors.amber);
      case 'whatsapp':
        return (Icons.phone_rounded, AppColors.blue);
      case 'email':
        return (Icons.alternate_email_rounded, AppColors.blue);
      case 'post':
        return (Icons.post_add_rounded, AppColors.brand);
      case 'training':
        return (Icons.school_rounded, AppColors.emerald);
      default:
        return (Icons.history_rounded, AppColors.textMuted);
    }
  }
}
