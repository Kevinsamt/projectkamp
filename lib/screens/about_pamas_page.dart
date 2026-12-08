import 'package:flutter/material.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Halaman "Tentang PAMAS" yang dibuka di atas portal lewat ikon info.
///
/// Dibuka sebagai halaman biasa (dengan tombol kembali) sehingga pengguna yang
/// sudah login tetap berada di sesinya — tidak terlempar ke halaman tamu yang
/// seolah meminta login ulang.
class AboutPamasPage extends StatelessWidget {
  const AboutPamasPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Tentang PAMAS', style: headingStyle(18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: portalCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tentang PAMAS', style: headingStyle(20)),
                const SizedBox(height: 10),
                Text(
                  'PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan) adalah wadah '
                  'bagi alumni dan mahasiswa untuk saling terhubung. Portal ini '
                  'disusun agar informasi lowongan kerja dari mitra resmi sampai '
                  'secara terverifikasi, serta memudahkan anggota berbagi '
                  'pengalaman karier.',
                  style: bodyMutedStyle(
                    size: 14.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.divider),
                const SizedBox(height: 14),
                Text(
                  'Keamanan akun dilengkapi verifikasi WhatsApp OTP satu kata '
                  'kunci (PAMAS) agar hanya anggota terverifikasi yang dapat '
                  'melamar dan mempublikasikan kabar.',
                  style: bodyMutedStyle(size: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
