import 'api_repository.dart';

class StockRepository extends ApiRepository {
  StockRepository(super.dio);

  Future<List<Map<String, dynamic>>> list() => request(() async {
    final response = await dio.get(
      '/stock',
      queryParameters: const {'per_page': 100},
    );
    return paginatedItemsOf(response, endpoint: '/stock');
  });

  Future<List<Map<String, dynamic>>> movements() => request(() async {
    final response = await dio.get(
      '/stock/movements',
      queryParameters: const {'per_page': 100},
    );
    return paginatedItemsOf(response, endpoint: '/stock/movements');
  });

  Future<Map<String, dynamic>> adjust({
    required int productId,
    required int quantity,
    required bool incoming,
    required String reason,
  }) => request(() async {
    final response = await dio.post(
      incoming ? '/stock/in' : '/stock/damaged',
      data: {
        'product_id': productId,
        'quantity': quantity,
        if (reason.isNotEmpty || !incoming) 'reason': reason,
      },
    );
    return mapOf(
      dataOf(response, endpoint: incoming ? '/stock/in' : '/stock/damaged'),
      context: 'data produk stok',
    );
  });
}
