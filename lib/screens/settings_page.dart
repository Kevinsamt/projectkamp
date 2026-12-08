import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/screens/legal_about_pages.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Halaman Pengaturan: Mode Gelap/Terang, Pusat Bantuan (Chat Staff & Admin),
/// About, Kebijakan Privasi, dan Syarat & Ketentuan.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final store = PortalScope.of(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Pengaturan', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          Text('Tampilan', style: palette.headingStyle(15)),
          const SizedBox(height: 10),
          Material(
            color: palette.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('dark-mode-switch'),
                  secondary: Icon(
                    store.isDarkMode
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    color: palette.accent,
                  ),
                  title: Text(
                    'Mode Gelap (Dark Mode)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: palette.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    store.isDarkMode ? 'Tema Gelap aktif' : 'Tema Terang aktif',
                    style: palette.bodyMutedStyle(size: 12),
                  ),
                  value: store.isDarkMode,
                  onChanged: store.toggleDarkMode,
                ),
                Divider(height: 1, color: palette.divider),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ThemeOptionButton(
                          key: const Key('theme-light-btn'),
                          label: 'Light Mode',
                          icon: Icons.light_mode_outlined,
                          selected: !store.isDarkMode,
                          onTap: () => store.setThemeMode(ThemeMode.light),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ThemeOptionButton(
                          key: const Key('theme-dark-btn'),
                          label: 'Dark Mode',
                          icon: Icons.dark_mode_outlined,
                          selected: store.isDarkMode,
                          onTap: () => store.setThemeMode(ThemeMode.dark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Bantuan & Dukungan', style: palette.headingStyle(15)),
          const SizedBox(height: 10),
          _SettingsTile(
            key: const Key('settings-help-center'),
            icon: Icons.headset_mic_outlined,
            title: 'Pusat Bantuan',
            subtitle: 'Chat langsung dengan Staff atau Admin PAMAS (terpisah)',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HelpCenterPage()),
            ),
          ),
          const SizedBox(height: 20),
          Text('Informasi & Legal', style: palette.headingStyle(15)),
          const SizedBox(height: 10),
          _SettingsTile(
            key: const Key('settings-about'),
            icon: Icons.info_outline_rounded,
            title: 'About / Tentang Aplikasi',
            subtitle: 'Pasukan Alumni · Career Connect v1.0.0',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutAppPage()),
            ),
          ),
          const SizedBox(height: 10),
          _SettingsTile(
            key: const Key('settings-privacy'),
            icon: Icons.privacy_tip_outlined,
            title: 'Kebijakan Privasi',
            subtitle: 'Perlindungan data pribadi & dokumen (CV, KTP, KK, SKCK)',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyPolicyPage(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _SettingsTile(
            key: const Key('settings-terms'),
            icon: Icons.gavel_rounded,
            title: 'Syarat & Ketentuan',
            subtitle: 'Aturan keanggotaan, dokumen & penggunaan portal',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const TermsConditionsPage(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionButton extends StatelessWidget {
  const _ThemeOptionButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.sageSoft : palette.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? palette.accent : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? palette.accent : palette.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? palette.accent : palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: palette.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: palette.bodyMutedStyle(size: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}
