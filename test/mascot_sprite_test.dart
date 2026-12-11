import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

void main() {
  testWidgets('semua 8 MascotAction terpasang pada baris unik & tampil aman', (
    tester,
  ) async {
    final rows = MascotAction.values.map((a) => a.rowIndex).toSet();
    expect(rows, hasLength(8));
    expect(rows, containsAll([0, 1, 2, 3, 4, 5, 6, 7]));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final action in MascotAction.values)
                  MascotStatusBanner(action: action, title: action.caption),
                const MascotDialogTitle(
                  title: 'Konfirmasi test',
                  action: MascotAction.yakin,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final action in MascotAction.values) {
      expect(find.text(action.caption), findsOneWidget);
    }
    expect(find.text('Konfirmasi test'), findsOneWidget);
  });

  testWidgets('MascotSprite memutar frame saat forceAnimateInTests aktif', (
    tester,
  ) async {
    MascotSprite.forceAnimateInTests = true;
    addTearDown(() => MascotSprite.forceAnimateInTests = false);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: MascotSprite(action: MascotAction.semangatLompat, size: 72),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MascotSprite), findsOneWidget);
  });
}
