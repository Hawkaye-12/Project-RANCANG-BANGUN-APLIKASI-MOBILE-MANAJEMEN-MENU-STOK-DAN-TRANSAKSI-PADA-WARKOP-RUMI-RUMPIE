import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rumirumpie/core/network/dio_client.dart';
import 'package:rumirumpie/data/repositories/api_repository.dart';
import 'package:rumirumpie/pos_models.dart';
import 'package:rumirumpie/pos_store.dart';

class _TestApiRepository extends ApiRepository {
  _TestApiRepository() : super(Dio());
}

void main() {
  test('API data parser accepts a list payload for categories', () {
    final repository = _TestApiRepository();
    final response = Response<dynamic>(
      requestOptions: RequestOptions(path: '/categories'),
      data: {
        'success': true,
        'message': 'Daftar kategori berhasil diambil.',
        'data': [
          {'id': 1, 'name': 'Minuman'},
        ],
      },
    );

    final data = repository.dataOf(response, endpoint: '/categories');

    expect(repository.listOf(data, context: 'data /categories'), [
      {'id': 1, 'name': 'Minuman'},
    ]);
  });

  test('API parser rejects treating category data as an object', () {
    final repository = _TestApiRepository();

    expect(
      () => repository.mapOf([
        {'id': 1, 'name': 'Minuman'},
      ], context: 'data /categories'),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('data /categories harus berupa objek (Map)'),
        ),
      ),
    );
  });

  test('API parser extracts items from a paginated response object', () {
    final repository = _TestApiRepository();
    final response = Response<dynamic>(
      requestOptions: RequestOptions(path: '/products'),
      data: {
        'success': true,
        'message': 'Daftar produk berhasil diambil.',
        'data': {
          'items': [
            {'id': 1, 'name': 'Kopi'},
          ],
          'pagination': {'current_page': 1, 'total': 1},
        },
      },
    );

    expect(repository.paginatedItemsOf(response, endpoint: '/products'), [
      {'id': 1, 'name': 'Kopi'},
    ]);
  });

  test(
    'API parser reports a clear message when the payload shape is wrong',
    () {
      final repository = _TestApiRepository();

      expect(
        () => repository.listOf({'id': 1}, context: 'data /categories'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('data /categories harus berupa daftar (List)'),
          ),
        ),
      );
    },
  );

  test('API errors preserve the server message and validation details', () {
    final exception = ApiException.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/transactions'),
        response: Response(
          requestOptions: RequestOptions(path: '/transactions'),
          statusCode: 422,
          data: {
            'success': false,
            'message': 'Stok Kopi Susu tidak mencukupi.',
            'errors': {
              'items': ['Stok Kopi Susu tidak mencukupi.'],
            },
          },
        ),
      ),
    );

    expect(exception.statusCode, 422);
    expect(exception.message, 'Stok Kopi Susu tidak mencukupi.');
    expect(exception.toString(), contains('Stok Kopi Susu tidak mencukupi.'));
  });

  test('product copies preserve server image and active state', () {
    const product = Product(
      id: '1',
      name: 'Kopi',
      category: 'Minuman',
      price: 22000,
      stock: 5,
      lowStockThreshold: 2,
      unit: 'unit',
      imageData: 'http://127.0.0.1:8000/storage/products/kopi.jpg',
      isActive: false,
    );

    final updated = product.copyWith(price: 25000);

    expect(updated.price, 25000);
    expect(updated.imageData, product.imageData);
    expect(updated.isActive, isFalse);
  });

  test('product state is exposed as an immutable snapshot', () {
    final product = Product(
      id: '1',
      name: 'Kopi',
      category: 'Minuman',
      price: 22000,
      stock: 5,
      lowStockThreshold: 2,
      unit: 'unit',
    );
    final store = PosStore.forTesting(
      products: [product],
      categories: const {},
    );

    expect(store.products, [product]);
    expect(() => store.products.removeAt(0), throwsUnsupportedError);
  });

  test('cart state copies freeze their item map', () {
    final mutableItems = <String, CartLine>{
      '1': const CartLine(productId: '1', quantity: 1),
    };
    final state = CartState(items: mutableItems);
    mutableItems.clear();

    expect(state.items['1']?.quantity, 1);
    expect(
      () => state.items['2'] = const CartLine(productId: '2', quantity: 1),
      throwsUnsupportedError,
    );
    expect(state.copyWith(discount: 500).items, state.items);
  });

  test('sale copies preserve the backend transaction code', () {
    final sale = Sale(
      id: '12',
      code: 'TRX-20261030-0001',
      createdAt: DateTime(2026, 10, 30),
      lines: const [],
      subtotal: 10000,
      discount: 0,
      total: 10000,
      paid: 10000,
      change: 0,
      paymentMethod: 'Tunai',
      table: 'Meja 1',
    );

    expect(sale.copyWith(cancelled: true).code, 'TRX-20261030-0001');
  });

  test('API integer parser accepts numbers, numeric strings, and null', () {
    expect(parseApiInt(54800), 54800);
    expect(parseApiInt(54800.9), 54800);
    expect(parseApiInt('54800'), 54800);
    expect(parseApiInt(' 54800 '), 54800);
    expect(parseApiInt(null), 0);
  });

  test('product and sale models parse numeric API strings and numbers', () {
    final product = Product.fromJson({
      'id': 1,
      'name': 'Kopi',
      'category': 'Minuman',
      'price': '22000',
      'stock': 5.0,
      'lowStockThreshold': null,
      'unit': 'unit',
    });
    final line = SaleLine.fromJson({
      'productId': '1',
      'name': 'Kopi',
      'price': '22000',
      'quantity': 2.0,
    });

    expect(product.price, 22000);
    expect(product.stock, 5);
    expect(product.lowStockThreshold, 0);
    expect(line.price, 22000);
    expect(line.quantity, 2);
  });
}
