import 'package:absen_kuy/features/event/presentation/pages/event_list_page.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventListPage tanpa UKM aktif', () {
    testWidgets('menampilkan keadaan kosong tanpa kegiatan demo',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: EventListPage(group: null)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada UKM aktif'), findsOneWidget);
      expect(
        find.text('Gabung ke UKM dari Beranda untuk melihat kegiatan.'),
        findsOneWidget,
      );
      expect(find.text('Rapat Pleno & Evaluasi Mingguan'), findsNothing);
      expect(find.text('Buat Kegiatan'), findsNothing);
    });
  });
}
