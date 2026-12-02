import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumirumpie/main.dart';
import 'package:rumirumpie/pos_models.dart';
import 'package:rumirumpie/pos_store.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('menu create and delete update menu and cashier immediately', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = PosStore.forTesting(
      products: const [],
      categories: const {'Minuman': 1},
      actions: PosStoreTestActions(
        saveProduct: (product) async => {
          'id': 42,
          'category_id': 1,
          'category': {'id': 1, 'name': product.category},
          'name': product.name,
          'price': product.price,
          'image_url': null,
          'stock': product.stock,
          'min_stock': product.lowStockThreshold,
          'is_active': product.isActive,
        },
        deleteProduct: (_) async => 'Produk berhasil dihapus.',
        refresh: () async {},
      ),
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PosHome(store: store, onLogout: () {}),
      ),
    );
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();

    await store.saveProduct(
      const Product(
        id: 'temporary',
        name: 'Menu Latte',
        category: 'Minuman',
        price: 18000,
        stock: 5,
        lowStockThreshold: 1,
        unit: 'gelas',
      ),
    );
    await tester.pumpAndSettle();
    expect(store.products.single.id, '42');
    expect(find.text('Menu Latte'), findsOneWidget);

    await tester.tap(find.text('Kasir').last);
    await tester.pumpAndSettle();
    expect(find.text('Menu Latte'), findsOneWidget);

    await store.deleteProduct('42');
    await tester.pumpAndSettle();
    expect(store.products, isEmpty);
    expect(find.text('Menu Latte'), findsNothing);

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Menu Latte'), findsNothing);
  });

  testWidgets('paid sale immediately reduces cashier product stock', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final product = const Product(
      id: '1',
      name: 'Americano',
      category: 'Minuman',
      price: 10000,
      stock: 5,
      lowStockThreshold: 1,
      unit: 'gelas',
    );
    final store = PosStore.forTesting(
      products: [product],
      categories: const {'Minuman': 1},
      actions: PosStoreTestActions(
        createTransaction: (body) async {
          final item = (body['items'] as List).single as Map;
          final quantity = item['quantity'] as int;
          return {
            'id': 1,
            'code': 'TRX-1',
            'created_at': DateTime.now().toIso8601String(),
            'order_type': 'take_away',
            'table_number': null,
            'subtotal': product.price * quantity,
            'discount_amount': 0,
            'total': product.price * quantity,
            'amount_paid': product.price * quantity,
            'change_amount': 0,
            'payment_method': 'cash',
            'status': 'completed',
            'items': [
              {
                'id': 1,
                'product_id': 1,
                'product_name': product.name,
                'price': product.price,
                'quantity': quantity,
                'note': null,
                'subtotal': product.price * quantity,
              },
            ],
          };
        },
        refresh: () async {},
      ),
    );
    addTearDown(store.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PosHome(store: store, onLogout: () {}),
      ),
    );
    await tester.tap(find.text('Kasir'));
    await tester.pumpAndSettle();
    expect(find.text('Stok 5'), findsOneWidget);

    await store.addToCart('1');
    await store.addToCart('1');
    await store.checkout(
      paymentMethod: 'Tunai',
      paid: 20000,
      discount: 0,
      table: 'Bawa pulang',
      dineIn: false,
    );
    await tester.pumpAndSettle();

    expect(store.products.single.stock, 3);
    expect(store.stockProducts.single.stock, 3);
    expect(find.text('Stok 3'), findsOneWidget);
    expect(store.transactions, hasLength(1));
  });
}
