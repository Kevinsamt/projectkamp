import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/main.dart';

void main() {
  testWidgets('Google login opens Pasukan Alumni Beranda', (tester) async {
    await tester.pumpWidget(const SambungApp());

    expect(find.text('Lanjut dengan Google'), findsOneWidget);
    await tester.tap(find.text('Lanjut dengan Google'));
    await tester.pumpAndSettle();

    expect(
      find.text('Halo, Andi! Peluang baik menunggu langkah hebatmu.'),
      findsOneWidget,
    );
    expect(find.text('Temukan Peluangmu'), findsOneWidget);
    expect(find.text('Digital Marketing Specialist'), findsWidgets);
  });

  testWidgets('OTP login validates email before entering', (tester) async {
    await tester.pumpWidget(const SambungApp());

    await tester.tap(find.text('Kirim kode'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan alamat email yang valid'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'andi@example.com');
    await tester.tap(find.text('Kirim kode'));
    await tester.pumpAndSettle();

    expect(find.text('Temukan Peluangmu'), findsOneWidget);
  });

  testWidgets('Tapping job opens full-page JobDetailPage and PT profile', (
    tester,
  ) async {
    await tester.pumpWidget(const SambungApp());
    await tester.tap(find.text('Lanjut dengan Google'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Digital Marketing Specialist').first);
    await tester.pumpAndSettle();

    expect(find.text('Detail Lowongan'), findsOneWidget);
    expect(find.text('Lihat PT'), findsOneWidget);

    await tester.tap(find.text('Lihat PT'));
    await tester.pumpAndSettle();

    expect(find.text('Profil Perusahaan'), findsOneWidget);
    expect(find.text('Tentang PT Bank Sumut'), findsOneWidget);
  });

  testWidgets('Tapping Mitra perusahaan opens CompaniesListPage and logout works', (
    tester,
  ) async {
    await tester.pumpWidget(const SambungApp());
    await tester.tap(find.text('Lanjut dengan Google'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mitra perusahaan'));
    await tester.pumpAndSettle();
    expect(find.text('Mitra Perusahaan (PT)'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Andi Pratama'), findsOneWidget);

    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Lanjut dengan Google'), findsOneWidget);
  });
}
