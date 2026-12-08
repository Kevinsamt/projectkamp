import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Pusat Bantuan: mengarahkan anggota ke dua chat langsung yang terpisah
/// di aplikasi, yaitu Chat Staff dan Chat Admin.
class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);
    final staffMessages = store.supportMessagesFor(SupportChannel.staff);
    final adminMessages = store.supportMessagesFor(SupportChannel.admin);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Pusat Bantuan', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Text('Pilih Tujuan Chat Langsung', style: palette.headingStyle(18)),
          const SizedBox(height: 6),
          Text(
            'Chat ke Staff dan Admin memiliki ruang percakapan berbeda langsung di dalam aplikasi agar keluhan Anda ditangani tim yang tepat.',
            style: palette.bodyMutedStyle(size: 13),
          ),
          const SizedBox(height: 16),
          _SupportChannelCard(
            key: const Key('open-staff-chat'),
            channel: SupportChannel.staff,
            icon: Icons.support_agent_rounded,
            accentColor: AppColors.teal,
            badgeBg: palette.sageSoft,
            messageCount: staffMessages.length,
            lastPreview: staffMessages.isEmpty
                ? 'Mulai percakapan dengan Staff PAMAS'
                : staffMessages.last.text,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const SupportChatPage(channel: SupportChannel.staff),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SupportChannelCard(
            key: const Key('open-admin-chat'),
            channel: SupportChannel.admin,
            icon: Icons.admin_panel_settings_rounded,
            accentColor: AppColors.blue,
            badgeBg: palette.blueSoft,
            messageCount: adminMessages.length,
            lastPreview: adminMessages.isEmpty
                ? 'Mulai percakapan dengan Admin PAMAS'
                : adminMessages.last.text,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const SupportChatPage(channel: SupportChannel.admin),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Pertanyaan Umum', style: palette.headingStyle(16)),
          const SizedBox(height: 10),
          const _FaqTile(
            question: 'Kapan saya harus menghubungi Staff vs Admin?',
            answer:
                'Hubungi Staff untuk bantuan kelengkapan dokumen (CV, SKCK, KTP, KK, sertifikat), konsultasi karier, dan info pelatihan. Hubungi Admin untuk kendala akun/OTP, verifikasi lowongan, dan pelaporan konten.',
          ),
          const SizedBox(height: 10),
          const _FaqTile(
            question: 'Apakah riwayat chat Staff dan Admin terpisah?',
            answer:
                'Ya, ruang chat Staff dan Admin terpisah sepenuhnya dengan riwayat pesan dan petugas yang berbeda.',
          ),
        ],
      ),
    );
  }
}

class _SupportChannelCard extends StatelessWidget {
  const _SupportChannelCard({
    required this.channel,
    required this.icon,
    required this.accentColor,
    required this.badgeBg,
    required this.messageCount,
    required this.lastPreview,
    required this.onTap,
    super.key,
  });

  final SupportChannel channel;
  final IconData icon;
  final Color accentColor;
  final Color badgeBg;
  final int messageCount;
  final String lastPreview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: accentColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(channel.title, style: palette.headingStyle(15.5)),
                      const SizedBox(height: 2),
                      Text(
                        channel.roleTitle,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (messageCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$messageCount pesan',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: palette.textMuted),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              channel.description,
              style: palette.bodyMutedStyle(size: 12.5),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Text(
                lastPreview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: palette.bodyMutedStyle(
                  size: 12,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(answer, style: palette.bodyMutedStyle(size: 12.5)),
        ],
      ),
    );
  }
}

/// Ruang chat langsung di aplikasi untuk Staff atau Admin (terpisah berdasarkan [channel]).
class SupportChatPage extends StatefulWidget {
  const SupportChatPage({
    required this.channel,
    this.targetUserId,
    this.asTeamMember = false,
    super.key,
  });

  final SupportChannel channel;

  /// Diisi ketika Staff/Admin membalas percakapan anggota tertentu.
  final String? targetUserId;
  final bool asTeamMember;

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _send([String? preset]) {
    final text = (preset ?? _msgCtrl.text).trim();
    if (text.isEmpty) return;
    final store = PortalScope.read(context);
    if (widget.asTeamMember && widget.targetUserId != null) {
      store.replySupportMessage(
        channel: widget.channel,
        targetUserId: widget.targetUserId!,
        text: text,
      );
    } else {
      store.sendSupportMessage(channel: widget.channel, text: text);
    }
    if (preset == null) _msgCtrl.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  List<String> get _quickTopics => widget.channel == SupportChannel.staff
      ? const [
          'Cek dokumen CV & SKCK saya',
          'Cara melamar lowongan mitra',
          'Tanya sertifikat pelatihan',
        ]
      : const [
          'Kendala login OTP',
          'Laporkan postingan / lowongan',
          'Verifikasi pengajuan lowongan',
        ];

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);
    final isStaffChannel = widget.channel == SupportChannel.staff;
    final accent = isStaffChannel ? AppColors.teal : AppColors.blue;
    final softBg = isStaffChannel ? palette.sageSoft : palette.blueSoft;
    final messages = store.supportMessagesFor(
      widget.channel,
      userId: widget.targetUserId,
    );

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: softBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isStaffChannel
                    ? Icons.support_agent_rounded
                    : Icons.admin_panel_settings_rounded,
                size: 19,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.asTeamMember
                        ? 'Balas Chat (${widget.channel.roleTitle})'
                        : widget.channel.title,
                    style: palette.headingStyle(15.5),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    widget.channel.responseEstimate,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: softBg,
            child: Text(
              isStaffChannel
                  ? 'Ruang Chat Staff PAMAS — khusus layanan dokumen, lowongan & pelatihan.'
                  : 'Ruang Chat Admin PAMAS — khusus akun, OTP, moderasi & kendala sistem.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isStaffChannel
                                ? Icons.support_agent_rounded
                                : Icons.admin_panel_settings_rounded,
                            size: 42,
                            color: accent,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada pesan dengan ${isStaffChannel ? 'Staff' : 'Admin'}',
                            style: palette.headingStyle(16),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tulis pesan Anda di bawah untuk memulai percakapan langsung.',
                            textAlign: TextAlign.center,
                            style: palette.bodyMutedStyle(size: 12.5),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final msg = messages[i];
                      final isMine = widget.asTeamMember
                          ? msg.isFromTeam
                          : !msg.isFromTeam;
                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 300),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          decoration: BoxDecoration(
                            color: isMine ? accent : palette.surface,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMine ? 16 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 16),
                            ),
                            border: isMine
                                ? null
                                : Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${msg.senderName} · ${msg.timestampLabel}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: isMine
                                      ? Colors.white.withValues(alpha: 0.85)
                                      : accent,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                msg.text,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: isMine
                                      ? Colors.white
                                      : palette.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (!widget.asTeamMember)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  for (final topic in _quickTopics)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(topic),
                        backgroundColor: palette.surface,
                        side: BorderSide(color: palette.border),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: palette.textPrimary,
                        ),
                        onPressed: () => _send(topic),
                      ),
                    ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              decoration: BoxDecoration(
                color: palette.surface,
                border: Border(top: BorderSide(color: palette.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('support-chat-input'),
                      controller: _msgCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText:
                            'Tulis pesan ke ${isStaffChannel ? 'Staff' : 'Admin'}...',
                        hintStyle: TextStyle(
                          color: palette.textMuted,
                          fontSize: 13.5,
                        ),
                        filled: true,
                        fillColor: palette.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: palette.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(color: palette.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    key: const Key('support-chat-send'),
                    tooltip: 'Kirim pesan',
                    onPressed: () => _send(),
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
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
