import 'package:flutter/material.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/screens/umkm_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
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
                        'Pilih Chat AI untuk lihat status fitur atau Chat Admin untuk bantuan langsung.',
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
              badge: 'Segera Hadir',
              subtitle:
                  'Asisten AI PAMAS Connect sedang dalam tahap pembangunan bersama maskot chibi.',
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

/// Halaman Chat AI PAMAS yang sedang dalam tahap pembangunan (`In Building`),
/// selaras dengan tampilan UMKM (tower crane chibi beranimasi) plus pintasan
/// langsung ke Chat Admin / Customer Service.
class PamasAiChatPage extends StatelessWidget {
  const PamasAiChatPage({super.key});

  Future<void> _openAdminChat(BuildContext context) async {
    final store = PortalScope.read(context);
    if (store.currentUser == null) {
      final ok = await ensureCanParticipate(
        context,
        reason: 'Masuk untuk mengirim pesan ke Admin / Customer Service PAMAS.',
      );
      if (!ok || !context.mounted) return;
    }
    if (!context.mounted) return;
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
              child: Text('AI PAMAS Connect', style: headingStyle(16)),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              key: const Key('ai-switch-admin'),
              onPressed: () => _openAdminChat(context),
              icon: const Icon(Icons.support_agent_rounded, size: 17),
              label: const Text('Chat Admin'),
            ),
          ),
        ],
      ),
      body: InBuildingPageContent(
        title: 'AI PAMAS Connect',
        subtitle:
            'Asisten pintar untuk tanya info lowongan, pelatihan, dan CV ATS.',
        cardTitle: 'Asisten AI Sedang Dibangun',
        cardDescription:
            'Kami sedang menyiapkan fitur Chat AI PAMAS Connect agar anggota '
            'bisa langsung menanyakan info lowongan, kelas pelatihan, status '
            'lamaran, hingga panduan CV ATS secara otomatis.',
        crateLabel: 'AI',
        popupMessages: const [
          'Merakit asisten AI PAMAS!',
          'Putar modul info karier!',
          'Panduan CV ATS segera hadir',
          'Ketuk crane untuk info fitur',
        ],
        chips: const [
          (icon: Icons.work_outline_rounded, label: 'Info Lowongan Instan'),
          (icon: Icons.menu_book_outlined, label: 'Panduan Pelatihan'),
          (icon: Icons.description_outlined, label: 'Bantuan CV ATS'),
        ],
        extraAction: FilledButton.icon(
          onPressed: () => _openAdminChat(context),
          icon: const Icon(Icons.support_agent_rounded, size: 18),
          label: const Text('Langsung Chat Admin'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
        ),
        dialogTitle: 'AI PAMAS Connect',
        dialogSubtitle: 'Masih dalam tahap penyusunan',
        dialogDescription:
            'Fitur Chat AI sedang disiapkan. Sambil menunggu, kamu tetap bisa '
            'langsung menghubungi Admin / Staff PAMAS lewat tombol Chat Admin.',
        dialogFeatures: const [
          (icon: Icons.smart_toy_outlined, label: 'Tanya Jawab Karier Otomatis'),
          (icon: Icons.support_agent_rounded, label: 'Terhubung ke Chat Admin'),
        ],
        bannerAction: MascotAction.pleaseWait,
        bannerTitle: 'Butuh Bantuan Sekarang?',
        bannerSubtitle:
            'Tekan tombol Chat Admin kapan saja untuk terhubung langsung dengan staff & admin PAMAS.',
      ),
    );
  }
}
