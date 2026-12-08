import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/theme/app_colors.dart';

class AboutAppPage extends StatelessWidget {
  const AboutAppPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Tentang Aplikasi', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: palette.primaryAction,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Pasukan Alumni · Career Connect',
                  textAlign: TextAlign.center,
                  style: palette.headingStyle(19),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sambung App · Versi 1.0.0',
                  style: palette.bodyMutedStyle(size: 13),
                ),
                const SizedBox(height: 14),
                Text(
                  'Platform resmi penghubung karier, berbagi informasi lowongan terverifikasi, pelatihan kompetensi, serta jejaring komunitas anggota PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _LegalSectionCard(
            title: 'Fitur Utama',
            body:
                '• Kabar Pasukan: feed berbagi cerita, pencapaian, dan pengumuman.\n'
                '• Lowongan Terverifikasi: peluang kerja dari mitra perusahaan dan referral alumni.\n'
                '• Pelatihan Kompetensi: kelas gratis & bersertifikat untuk persiapan karier.\n'
                '• Profil & Dokumen Lengkap: kelola CV, SKCK, KTP, KK, sertifikat, pengalaman kerja, dan keahlian.\n'
                '• Pusat Bantuan Terpadu: chat langsung terpisah dengan Staff dan Admin.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: 'Pengelola & Kontak',
            body:
                'Dikelola oleh Tim Pengelola Portal PAMAS.\n'
                'Untuk bantuan layanan karier & dokumen hubungi Staff PAMAS, dan untuk kendala akun/sistem hubungi Admin PAMAS melalui menu Pusat Bantuan.',
          ),
        ],
      ),
    );
  }
}

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Kebijakan Privasi', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Terakhir diperbarui: Desember 2026',
            style: palette.bodyMutedStyle(size: 12),
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '1. Data yang Kami Kumpulkan',
            body:
                'Aplikasi mengumpulkan informasi akun yang didaftarkan (nama, email, nomor WhatsApp), informasi profil (foto profil, NIM, asal tamatan, tentang saya, keahlian, pengalaman kerja, media sosial), serta dokumen pendukung lamaran yang Anda unggah seperti CV, SKCK, KTP, KK, dan sertifikat.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '2. Penggunaan Informasi',
            body:
                'Data Anda digunakan untuk memverifikasi keanggotaan PAMAS melalui OTP, memproses lamaran kerja, menampilkan profil publik terbatas kepada sesama anggota (tanpa menampilkan email, nomor WhatsApp, maupun dokumen pribadi seperti KTP/KK/SKCK), serta menyediakan layanan bantuan.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '3. Kerahasiaan Dokumen Pribadi',
            body:
                'Dokumen sensitif seperti KTP, Kartu Keluarga (KK), SKCK, CV, dan sertifikat tidak ditampilkan ke feed publik maupun pencarian anggota. Dokumen hanya digunakan untuk kelengkapan verifikasi atau proses lamaran kerja yang Anda setujui.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '4. Kendali & Pembaruan Data',
            body:
                'Anda dapat mengubah biodata, mengganti foto profil, serta menambahkan atau menghapus dokumen kapan saja melalui halaman Profil. Jika membutuhkan penonaktifan akun atau bantuan privasi, silakan hubungi Admin PAMAS melalui Pusat Bantuan.',
          ),
        ],
      ),
    );
  }
}

class TermsConditionsPage extends StatelessWidget {
  const TermsConditionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Syarat & Ketentuan', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          Text(
            'Ketentuan Penggunaan Portal PAMAS',
            style: palette.bodyMutedStyle(size: 12),
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '1. Keanggotaan & Akses Akun',
            body:
                'Akses penuh untuk melamar pekerjaan, menyimpan lowongan, mengunggah dokumen, dan membuat postingan hanya berlaku bagi anggota PAMAS yang telah terdaftar dan terverifikasi.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '2. Keaslian Data & Dokumen',
            body:
                'Pengguna wajib memastikan kebenaran identitas (termasuk NIM dan riwayat tamatan), pengalaman kerja, serta keaslian seluruh dokumen yang diunggah (CV, SKCK, KTP, KK, dan sertifikat). Pemalsuan dokumen dapat mengakibatkan penonaktifan akun.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '3. Pengajuan Lowongan & Etika Komunitas',
            body:
                'Setiap lowongan yang diajukan anggota akan melalui verifikasi admin sebelum ditayangkan. Pengguna dilarang mengunggah konten penipuan, ujaran kebencian, spam, atau informasi lowongan palsu di feed Beranda.',
          ),
          const SizedBox(height: 12),
          const _LegalSectionCard(
            title: '4. Perubahan Layanan',
            body:
                'Pengelola portal berhak melakukan pembaruan fitur, moderasi konten, serta penyesuaian syarat & ketentuan demi menjaga keamanan dan kenyamanan seluruh anggota PAMAS.',
          ),
        ],
      ),
    );
  }
}

class _LegalSectionCard extends StatelessWidget {
  const _LegalSectionCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: palette.headingStyle(15)),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
