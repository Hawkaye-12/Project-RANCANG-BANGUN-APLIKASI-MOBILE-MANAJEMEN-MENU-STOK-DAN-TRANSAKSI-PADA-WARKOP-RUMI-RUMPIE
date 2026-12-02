import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rumirumpie/main.dart';
import 'package:rumirumpie/pos_models.dart';
import 'package:rumirumpie/pos_store.dart';

void main() {
  testWidgets('Americano taps immediately update cart and total', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = PosStore.forTesting(
      categories: const {'Minuman': 1},
      products: const [
        Product(
          id: '1',
          name: 'Americano',
          category: 'Minuman',
          price: 18000,
          stock: 20,
          lowStockThreshold: 1,
          unit: 'gelas',
        ),
      ],
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PosHome(store: store, onLogout: () {}),
      ),
    );
    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('0 item'), findsOneWidget);
    expect(find.text('Stok 20'), findsOneWidget);

    await tester.tap(find.text('Americano').first);
    await tester.pump();

    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Americano'), findsNWidgets(2));
    expect(find.text('Rp 18.000 × 1'), findsOneWidget);
    expect(store.cart['1']?.quantity, 1);
    expect(find.text('Rp 18.000'), findsNWidgets(3));
    expect(find.text('Stok 20'), findsOneWidget);

    await tester.tap(find.text('Americano').first);
    await tester.pump();

    expect(find.text('2 item'), findsOneWidget);
    expect(find.text('Americano'), findsNWidgets(2));
    expect(find.text('Rp 18.000 × 2'), findsOneWidget);
    expect(store.cart['1']?.quantity, 2);
    expect(find.text('Rp 36.000'), findsNWidgets(2));
    expect(find.text('Stok 20'), findsOneWidget);
  });

  testWidgets('payment dialog validates cash and supports manual QRIS', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PaymentDialog(total: 10000))),
    );

    expect(find.text('Rp 10.000'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '5000');
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '5000',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Uang diterima kurang dari total tagihan.'),
      findsOneWidget,
    );

    await tester.tap(find.text('QRIS manual'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Konfirmasi pembayaran QRIS secara manual sebelum menyelesaikan transaksi.',
      ),
      findsOneWidget,
    );
  });
}
