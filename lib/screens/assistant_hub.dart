import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/chat_widgets.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Membuka pusat bantuan dari tombol maskot chibi di Beranda:
/// menyediakan dua jalur langsung — **Chat AI PAMAS** dan **Chat Admin (CS)**.
Future<void> showAssistantHubSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (ctx) => _AssistantHubSheet(hostContext: context),
  );
}

class _AssistantHubSheet extends StatelessWidget {
  const _AssistantHubSheet({required this.hostContext});

  final BuildContext hostContext;

  Future<void> _openAiChat(BuildContext sheetCtx) async {
    Navigator.of(sheetCtx).pop();
    if (!hostContext.mounted) return;
    await Navigator.of(hostContext).push(
      MaterialPageRoute<void>(builder: (_) => const PamasAiChatPage()),
    );
  }

  Future<void> _openAdminChat(BuildContext sheetCtx) async {
    Navigator.of(sheetCtx).pop();
    if (!hostContext.mounted) return;
    final store = PortalScope.read(hostContext);
    if (store.currentUser == null) {
      final ok = await ensureCanParticipate(
        hostContext,
        reason: 'Masuk untuk mengirim pesan ke Admin / Customer Service PAMAS.',
      );
      if (!ok || !hostContext.mounted) return;
    }
    if (!hostContext.mounted) return;
    await Navigator.of(hostContext).push(
      MaterialPageRoute<void>(builder: (_) => const SupportChatPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final unread = store.myChat?.unreadForUser ?? 0;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const MascotSprite(
                  action: MascotAction.selamatDatang,
                  size: 52,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pusat Bantuan PAMAS', style: headingStyle(17)),
                      const SizedBox(height: 2),
                      Text(
                        'Pilih Tanya AI untuk jawaban cepat atau Chat Admin untuk bantuan langsung.',
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _HubOptionCard(
              key: const Key('hub-open-ai'),
              icon: Icons.smart_toy_outlined,
              accent: AppColors.brand,
              softBg: AppColors.brandSoft,
              title: 'Chat AI PAMAS',
              badge: 'Instan',
              subtitle:
                  'Tanya info lowongan aktif, kelas pelatihan, status lamaran, atau cara buat CV ATS.',
              onTap: () => _openAiChat(context),
            ),
            const SizedBox(height: 10),
            _HubOptionCard(
              key: const Key('hub-open-admin'),
              icon: Icons.support_agent_rounded,
              accent: AppColors.teal,
              softBg: AppColors.tealSoft,
              title: 'Chat Admin (Customer Service)',
              badge: unread > 0 ? '$unread baru' : null,
              subtitle:
                  'Terhubung langsung ke staff & admin PAMAS untuk verifikasi akun atau kendala khusus.',
              onTap: () => _openAdminChat(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubOptionCard extends StatelessWidget {
  const _HubOptionCard({
    required this.icon,
    required this.accent,
    required this.softBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    super.key,
  });

  final IconData icon;
  final Color accent;
  final Color softBg;
  final String title;
  final String subtitle;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: softBg,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: softBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(subtitle, style: bodyMutedStyle(size: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ruang obrolan asisten AI PAMAS Connect yang memakai data langsung portal
/// (serta `/api/ai/chat` di server bila kunci AI dikonfigurasi) dan menyediakan
/// tombol pintas untuk beralih ke Chat Admin kapan saja.
class PamasAiChatPage extends StatefulWidget {
  const PamasAiChatPage({super.key});

  @override
  State<PamasAiChatPage> createState() => _PamasAiChatPageState();
}

class _PamasAiChatPageState extends State<PamasAiChatPage> {
  final _scroll = ScrollController();
  final _input = TextEditingController();
  final List<_AiTurn> _turns = [];
  bool _thinking = false;

  static const _quickPrompts = <String>[
    'Lowongan aktif saat ini',
    'Kelas pelatihan tersedia',
    'Cara isi CV ATS & portofolio',
    'Cek status lamaran saya',
    'Hubungi Admin',
  ];

  @override
  void initState() {
    super.initState();
    _turns.add(
      const _AiTurn(
        fromAi: true,
        text:
            'Halo! Saya Asisten AI PAMAS Connect. Tanyakan seputar lowongan '
            'aktif, pelatihan, status lamaran, atau pengisian CV ATS. Kalau '
            'butuh bantuan langsung staff, ketuk "Chat Admin" di pojok kanan atas.',
        suggestAdmin: false,
      ),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _input.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _thinking) return;
    if (preset == null) _input.clear();

    setState(() {
      _turns.add(_AiTurn(fromAi: false, text: text));
      _thinking = true;
    });
    _scrollToEnd();

    final store = PortalScope.read(context);
    final serverReply = await store.askAiAssistant(text);
    final localFallback = PamasAiResponder.reply(text, store);
    final replyText = (serverReply != null && serverReply.trim().isNotEmpty)
        ? serverReply.trim()
        : localFallback.text;

    if (!mounted) return;
    setState(() {
      _thinking = false;
      _turns.add(
        _AiTurn(
          fromAi: true,
          text: replyText,
          suggestAdmin: localFallback.suggestAdmin,
        ),
      );
    });
    _scrollToEnd();
  }

  Future<void> _openAdminChat() async {
    final store = PortalScope.read(context);
    if (store.currentUser == null) {
      final ok = await ensureCanParticipate(
        context,
        reason: 'Masuk untuk mengirim pesan ke Admin / Customer Service PAMAS.',
      );
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SupportChatPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 4,
        title: Row(
          children: [
            const MascotSprite(action: MascotAction.lambai, size: 32),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('AI PAMAS Connect', style: headingStyle(16)),
                  Text(
                    'Asisten portal & informasi karier',
                    style: bodyMutedStyle(size: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              key: const Key('ai-switch-admin'),
              onPressed: _openAdminChat,
              icon: const Icon(Icons.support_agent_rounded, size: 17),
              label: const Text('Chat Admin'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              itemCount: _turns.length + (_thinking ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _turns.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        const MascotSprite(
                          action: MascotAction.pleaseWait,
                          size: 26,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'AI sedang mengetik...',
                          style: bodyMutedStyle(size: 12),
                        ),
                      ],
                    ),
                  );
                }
                final turn = _turns[i];
                final msg = ChatMessage(
                  id: 'ai-$i',
                  senderId: turn.fromAi ? 'ai' : 'me',
                  senderRole: turn.fromAi ? 'staff' : 'anggota',
                  text: turn.text,
                  createdAgo: turn.fromAi ? 'AI PAMAS' : 'Kamu',
                );
                return Column(
                  crossAxisAlignment: turn.fromAi
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  children: [
                    ChatBubble(message: msg, mine: !turn.fromAi),
                    if (turn.fromAi && turn.suggestAdmin)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 6),
                        child: OutlinedButton.icon(
                          onPressed: _openAdminChat,
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            size: 16,
                          ),
                          label: const Text('Buka Chat Admin'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.teal,
                            side: const BorderSide(color: AppColors.border),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _quickPrompts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) => ActionChip(
                label: Text(
                  _quickPrompts[i],
                  style: const TextStyle(fontSize: 12),
                ),
                backgroundColor: AppColors.surface,
                side: const BorderSide(color: AppColors.border),
                onPressed: _thinking ? null : () => _send(_quickPrompts[i]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SafeArea(
            top: false,
            child: Container(
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('ai-chat-input'),
                      controller: _input,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 1,
                      maxLines: 3,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Tanya AI seputar PAMAS Connect...',
                        filled: true,
                        fillColor: AppColors.background,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    key: const Key('ai-chat-send'),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.brand,
                    ),
                    onPressed: _thinking ? null : () => _send(),
                    icon: const Icon(Icons.send_rounded, size: 19),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiTurn {
  const _AiTurn({
    required this.fromAi,
    required this.text,
    this.suggestAdmin = false,
  });

  final bool fromAi;
  final String text;
  final bool suggestAdmin;
}

/// Mesin penjawab AI lokal berbasis data live [PortalStore] (lowongan,
/// pelatihan, status lamaran, profil CV ATS, dan panduan bantuan PAMAS).
class PamasAiResponder {
  const PamasAiResponder._();

  static ({String text, bool suggestAdmin}) reply(
    String rawQuery,
    PortalStore store,
  ) {
    final q = rawQuery.trim().toLowerCase();

    if (_hasAny(q, ['admin', 'staff', 'cs', 'customer service', 'komplain', 'lapor', 'bantuan manusia'])) {
      return (
        text:
            'Untuk kendala akun, verifikasi, atau pertanyaan yang perlu ditangani '
            'staff/admin PAMAS secara langsung, kamu bisa memakai tombol '
            '"Buka Chat Admin" di bawah ini.',
        suggestAdmin: true,
      );
    }

    if (_hasAny(q, ['lamaran', 'status', 'ditinjau', 'wawancara', 'diterima'])) {
      final me = store.currentUser;
      if (me == null) {
        return (
          text:
              'Masuk ke akunmu terlebih dahulu untuk melihat daftar dan status '
              'lamaran di menu "Lamaran" pada Beranda.',
          suggestAdmin: false,
        );
      }
      final apps = store.applications;
      if (apps.isEmpty) {
        return (
          text:
              'Saat ini kamu belum memiliki lamaran aktif (${store.jobs.length} '
              'lowongan tersedia di tab Lowongan). Pilih lowongan lalu tekan '
              '"Lamar Sekarang".',
          suggestAdmin: false,
        );
      }
      final lines = [
        for (final a in apps.take(4))
          '- ${a.job.title} (${a.job.company}): ${a.status}',
      ];
      return (
        text:
            'Kamu punya ${apps.length} lamaran tercatat:\n${lines.join('\n')}\n\n'
            'Detail progres tiap tahap bisa dibuka lewat menu "Lamaran".',
        suggestAdmin: false,
      );
    }

    if (_hasAny(q, ['loker', 'lowongan', 'kerja', 'magang', 'intern', 'remote', 'karir', 'karier'])) {
      final activeJobs = store.jobs.where((j) => !j.isClosed).toList();
      if (activeJobs.isEmpty) {
        return (
          text:
              'Belum ada lowongan aktif saat ini. Pantau terus tab Lowongan '
              'atau nyalakan notifikasi akun.',
          suggestAdmin: false,
        );
      }
      final filtered = activeJobs.where((j) {
        final hay =
            '${j.title} ${j.company} ${j.location} ${j.workType} ${j.workMode}'
                .toLowerCase();
        return q.split(RegExp(r'\s+')).any((w) => w.length >= 3 && hay.contains(w) && !_stopWords.contains(w));
      }).toList();
      final pick = (filtered.isNotEmpty ? filtered : activeJobs).take(4);
      final lines = [
        for (final j in pick)
          '- ${j.title} · ${j.company} (${j.workType}, ${j.workMode}, ${j.location})',
      ];
      return (
        text:
            'Saat ini ada ${activeJobs.length} lowongan aktif di PAMAS Connect:\n'
            '${lines.join('\n')}\n\n'
            'Buka tab "Lowongan" di bilah bawah untuk melihat syarat dan melamar.',
        suggestAdmin: false,
      );
    }

    if (_hasAny(q, ['latih', 'pelatihan', 'kelas', 'modul', 'sertifikat'])) {
      final list = store.trainings;
      if (list.isEmpty) {
        return (
          text:
              'Kelas pelatihan baru sedang disiapkan admin. Cek menu '
              '"Pelatihan" secara berkala ya!',
          suggestAdmin: false,
        );
      }
      final lines = [
        for (final t in list.take(4))
          '- ${t.title} (${t.badgeLabel} · ${t.instructor})',
      ];
      return (
        text:
            'Ada ${list.length} kelas pelatihan aktif:\n${lines.join('\n')}\n\n'
            'Buka menu "Pelatihan" di Beranda untuk mendaftar kelas dan mengumpulkan tugas.',
        suggestAdmin: false,
      );
    }

    if (_hasAny(q, ['cv', 'ats', 'profil', 'portofolio', 'pengalaman', 'pdf'])) {
      return (
        text:
            'Untuk menyiapkan CV ATS & portofolio di PAMAS Connect:\n'
            '1. Buka tab "Profil" → "Edit profil" untuk mengisi ringkasan, keahlian, pilihan jenis kerja (Full Time/Part Time/Magang), dan tombol "+ Tambah" pengalaman kerja/organisasi.\n'
            '2. Buka "CV & Portofolio" di Profil untuk menambah tautan portofolio serta mengunggah berkas PDF CV/sertifikat.\n'
            '3. Saat kamu melamar, admin dapat mengunduh berkasmu sebagai 1 PDF berformat ATS.',
        suggestAdmin: false,
      );
    }

    if (_hasAny(q, ['otp', 'password', 'sandi', 'login', 'masuk', 'daftar', 'verifikasi'])) {
      return (
        text:
            'Login PAMAS Connect menggunakan satu pintu (Email/WhatsApp + kata '
            'sandi) diikuti verifikasi OTP WhatsApp dengan mengirim kata kunci '
            '"PAMAS" ke bot resmi. Bila lupa sandi, gunakan tombol "Lupa password?" '
            'di halaman Masuk. Jika terkendala verifikasi akun, hubungi Admin.',
        suggestAdmin: true,
      );
    }

    if (_hasAny(q, ['umkm', 'usaha', 'jualan', 'etalase', 'produk'])) {
      return (
        text:
            'Halaman UMKM PAMAS saat ini masih dalam tahap pembangunan untuk '
            'menampung katalog usaha, daftar produk, dan kontak penjual alumni & mitra.',
        suggestAdmin: false,
      );
    }

    return (
      text:
          'Saya siap membantu info seputar ${store.jobs.length} lowongan aktif, '
          '${store.trainings.length} kelas pelatihan, cek status lamaran, atau '
          'panduan CV ATS. Coba ketik misalnya "Lowongan aktif", "Pelatihan", '
          '"Cara buat CV ATS", atau tekan "Buka Chat Admin" bila perlu bicara dengan staff.',
      suggestAdmin: true,
    );
  }

  static const _stopWords = {
    'ada',
    'yang',
    'apa',
    'aja',
    'untuk',
    'buat',
    'loker',
    'lowongan',
    'kerja',
    'info',
    'saat',
    'ini',
  };

  static bool _hasAny(String q, List<String> keywords) =>
      keywords.any(q.contains);
}
