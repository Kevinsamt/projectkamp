import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Hasil parsing satu baris CSV anggota.
class ParsedMemberRow {
  const ParsedMemberRow({required this.line, this.user, this.error});

  final int line;
  final PortalUser? user;
  final String? error;
}

/// Parse CSV anggota dengan kolom: nama,email,whatsapp,universitas
/// (universitas opsional, kolom setelahnya diabaikan). Semua hasil impor
/// berperan Anggota (tidak pernah admin).
/// Baris header (diawali "nama") dan baris kosong dilewati.
List<ParsedMemberRow> parseMemberCsv(String input) {
  final rows = <ParsedMemberRow>[];
  final lines = input.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i].trim();
    if (raw.isEmpty) continue;
    final cols = raw.split(RegExp(r'[;,]')).map((c) => c.trim()).toList();
    if (i == 0 && cols.first.toLowerCase() == 'nama') continue;
    final lineNo = i + 1;
    if (cols.length < 3) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Kolom kurang (min. 3)'));
      continue;
    }
    final name = cols[0];
    final email = cols[1];
    final phone = normalizePhone(cols[2]);
    if (name.isEmpty) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Nama kosong'));
      continue;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Email tidak valid'));
      continue;
    }
    if (phone.length < 10 || phone.length > 15) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Nomor WA tidak valid'));
      continue;
    }
    rows.add(
      ParsedMemberRow(
        line: lineNo,
        user: PortalUser(
          id: '',
          name: name,
          email: email,
          whatsapp: phone,
          role: UserRole.anggota,
          university: cols.length > 3 ? cols[3] : '',
        ),
      ),
    );
  }
  return rows;
}

/// Upload data anggota PAMAS secara massal (tempel isi CSV / Excel).
class AdminUploadPage extends StatefulWidget {
  const AdminUploadPage({super.key});

  @override
  State<AdminUploadPage> createState() => _AdminUploadPageState();
}

class _AdminUploadPageState extends State<AdminUploadPage> {
  final _controller = TextEditingController();
  List<ParsedMemberRow> _rows = const [];

  static const _example =
      'nama,email,whatsapp,universitas\n'
      'Budi Santoso,budi.santoso@gmail.com,081311112222,Universitas Sumatera Utara\n'
      'Rina Hutapea,rina.hutapea@gmail.com,081322223333,Universitas HKBP Nommensen';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _preview() => setState(() => _rows = parseMemberCsv(_controller.text));

  void _import() {
    final store = PortalScope.read(context);
    final valid = _rows.where((r) => r.user != null).map((r) => r.user!);
    final added = store.importUsers(valid.toList());
    final skipped = valid.length - added;
    showPortalSnackBar(
      context,
      '$added anggota ditambahkan'
      '${skipped > 0 ? ', $skipped dilewati (sudah terdaftar)' : ''}.',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _rows.where((r) => r.user != null).length;
    final invalid = _rows.length - valid;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Upload Data Anggota', style: headingStyle(18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Text(
            'Tempel data dari Excel / Google Sheets (format CSV). Kolom: '
            'nama, email, whatsapp, universitas (opsional).',
            style: bodyMutedStyle(size: 13),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                _controller.text = _example;
                _preview();
              },
              child: const Text('Isi contoh format'),
            ),
          ),
          TextField(
            key: const Key('upload-csv'),
            controller: _controller,
            minLines: 6,
            maxLines: 14,
            onChanged: (_) => _preview(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            decoration: InputDecoration(
              hintText: _example,
              hintStyle: const TextStyle(
                color: AppColors.textMuted,
                fontFamily: 'monospace',
                fontSize: 12,
              ),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          if (_rows.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              '$valid baris valid${invalid > 0 ? ' · $invalid bermasalah' : ''}',
              style: headingStyle(14),
            ),
            const SizedBox(height: 8),
            for (final row in _rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      row.user != null
                          ? Icons.check_circle_rounded
                          : Icons.error_rounded,
                      size: 16,
                      color: row.user != null
                          ? AppColors.emerald
                          : const Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        row.user != null
                            ? 'Baris ${row.line}: ${row.user!.name} · '
                                  '${row.user!.university.isEmpty ? row.user!.email : row.user!.university}'
                            : 'Baris ${row.line}: ${row.error}',
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: valid == 0 ? null : _import,
            icon: const Icon(Icons.upload_rounded),
            label: Text('Impor $valid anggota'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.navy,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}
