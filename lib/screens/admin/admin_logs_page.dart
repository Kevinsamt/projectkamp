import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

const _kShortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Dashboard aktivitas sistem untuk staff/admin (#7.2).
///
/// Menampilkan grafik pergerakan pengguna (masuk/keluar) 14 hari, tabel log
/// masuk/keluar terbaru lengkap dengan waktu & akun, lalu riwayat semua
/// aktivitas yang bisa dicari & difilter.
///
/// Konten dashboard log — tanpa Scaffold/AppBar, dipakai sebagai halaman di
/// panel admin (sidebar desktop) maupun saat dibuka full-screen di mobile.
class AdminLogsView extends StatefulWidget {
  const AdminLogsView({super.key});

  @override
  State<AdminLogsView> createState() => _AdminLogsViewState();
}

class _AdminLogsViewState extends State<AdminLogsView> {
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
    'chat_edit': 'Edit chat',
    'chat_delete': 'Hapus chat',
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

    // --- Seri pergerakan masuk/keluar untuk 14 hari terakhir (grafik) ---
    final masukByDay = <int, int>{};
    final keluarByDay = <int, int>{};
    for (final e in all) {
      if (e.type != 'login' && e.type != 'logout') continue;
      final d = _dateOf(e.atMs);
      if (d == null) continue;
      final k = DateTime(d.year, d.month, d.day).millisecondsSinceEpoch;
      if (e.type == 'login') {
        masukByDay[k] = (masukByDay[k] ?? 0) + 1;
      } else {
        keluarByDay[k] = (keluarByDay[k] ?? 0) + 1;
      }
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final series = <_DayMove>[];
    for (var i = 13; i >= 0; i--) {
      final day = today.subtract(Duration(days: i));
      final k = day.millisecondsSinceEpoch;
      series.add(_DayMove(day, masukByDay[k] ?? 0, keluarByDay[k] ?? 0));
    }
    final chartMax = series.fold<int>(
      1,
      (m, e) => [m, e.masuk, e.keluar].reduce((a, b) => a > b ? a : b),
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

    return ColoredBox(
      color: AppColors.background,
      child: ListView(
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

          // Riwayat aktivitas DIUTAMAKAN di atas (pencarian + filter).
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

          const SizedBox(height: 20),
          // Pergerakan masuk & keluar — bar ringkas (14 hari).
          Text('Pergerakan masuk & keluar', style: headingStyle(14.5)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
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
                    Expanded(
                      child: Text(
                        '14 hari terakhir',
                        style: bodyMutedStyle(size: 12),
                      ),
                    ),
                    const _Legend(color: AppColors.emerald, label: 'Masuk'),
                    const SizedBox(width: 12),
                    const _Legend(color: AppColors.amber, label: 'Keluar'),
                  ],
                ),
                const SizedBox(height: 12),
                _MovementChart(series: series, maxValue: chartMax),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu titik data per hari untuk grafik pergerakan.
class _DayMove {
  const _DayMove(this.day, this.masuk, this.keluar);

  final DateTime day;
  final int masuk;
  final int keluar;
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

/// Penanda warna seri pada grafik.
class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: bodyMutedStyle(size: 12)),
      ],
    );
  }
}

/// Grafik garis+area dua seri (masuk & keluar) untuk 14 hari.
class _MovementChart extends StatelessWidget {
  const _MovementChart({required this.series, required this.maxValue});

  final List<_DayMove> series;
  final int maxValue;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      width: double.infinity,
      child: CustomPaint(
        painter: _MovementChartPainter(series: series, maxValue: maxValue),
      ),
    );
  }
}

class _MovementChartPainter extends CustomPainter {
  _MovementChartPainter({required this.series, required this.maxValue});

  final List<_DayMove> series;
  final int maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 24.0, right = 8.0, top = 8.0, bottom = 20.0;
    final plotW = size.width - left - right;
    final plotH = size.height - top - bottom;
    if (plotW <= 0 || plotH <= 0 || series.isEmpty) return;
    final maxV = maxValue <= 0 ? 1 : maxValue;
    final baseY = top + plotH;

    final gridPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    const labelStyle = TextStyle(fontSize: 9.5, color: AppColors.textMuted);

    void yGrid(num v) {
      final y = baseY - (v / maxV) * plotH;
      canvas.drawLine(Offset(left, y), Offset(left + plotW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: '${v.round()}', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left - tp.width - 4, y - tp.height / 2));
    }

    yGrid(0);
    yGrid(maxV / 2);
    yGrid(maxV.toDouble());

    // Dua batang berkelompok per hari: masuk (hijau) & keluar (kuning).
    final slotW = plotW / series.length;
    final barW = (slotW * 0.30).clamp(2.0, 7.0).toDouble();
    const gap = 1.5;

    void drawBar(double x, int value, Color color) {
      final h = (value / maxV) * plotH;
      if (h <= 0) return;
      final rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(x, baseY - h, barW, h),
        topLeft: const Radius.circular(2),
        topRight: const Radius.circular(2),
      );
      canvas.drawRRect(rrect, Paint()..color = color);
    }

    for (var i = 0; i < series.length; i++) {
      final center = left + slotW * (i + 0.5);
      drawBar(center - barW - gap / 2, series[i].masuk, AppColors.emerald);
      drawBar(center + gap / 2, series[i].keluar, AppColors.amber);
    }

    void xLabel(int i) {
      final d = series[i].day;
      final tp = TextPainter(
        text: TextSpan(
          text: '${d.day} ${_kShortMonths[d.month - 1]}',
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final center = left + slotW * (i + 0.5);
      final x = (center - tp.width / 2)
          .clamp(left, left + plotW - tp.width)
          .toDouble();
      tp.paint(canvas, Offset(x, baseY + 6));
    }

    xLabel(0);
    if (series.length > 2) xLabel(series.length ~/ 2);
    xLabel(series.length - 1);
  }

  @override
  bool shouldRepaint(covariant _MovementChartPainter old) =>
      old.series != series || old.maxValue != maxValue;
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
        : '${_AdminLogsViewState._two(d.hour)}.${_AdminLogsViewState._two(d.minute)}';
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
      case 'chat_edit':
        return (Icons.edit_note_rounded, AppColors.blue);
      case 'chat_delete':
        return (Icons.delete_sweep_rounded, AppColors.danger);
      default:
        return (Icons.history_rounded, AppColors.textMuted);
    }
  }
}
