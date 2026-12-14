import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Panel admin: riwayat aktivitas sistem (#7.2).
///
/// Mencatat login, perubahan kata sandi / WhatsApp / email, dan pembuatan
/// postingan — lengkap dengan waktu dan akun yang melakukannya.
class AdminLogsPage extends StatefulWidget {
  const AdminLogsPage({super.key});

  @override
  State<AdminLogsPage> createState() => _AdminLogsPageState();
}

class _AdminLogsPageState extends State<AdminLogsPage> {
  String _filter = 'all';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final all = store.activityLog;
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Log Aktivitas', style: headingStyle(17)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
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
          ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          const Divider(height: 1, color: AppColors.divider),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty && _filter == 'all'
                          ? 'Belum ada aktivitas tercatat.'
                          : 'Tidak ada aktivitas yang cocok.',
                      style: bodyMutedStyle(size: 13),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _LogRow(entry: items[i]),
                  ),
          ),
        ],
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
          Text(entry.createdAgo, style: bodyMutedStyle(size: 11)),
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
