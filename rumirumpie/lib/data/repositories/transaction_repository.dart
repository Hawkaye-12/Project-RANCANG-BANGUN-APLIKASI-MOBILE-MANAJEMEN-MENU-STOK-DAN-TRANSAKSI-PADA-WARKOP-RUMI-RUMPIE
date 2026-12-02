import 'api_repository.dart';

class TransactionRepository extends ApiRepository {
  TransactionRepository(super.dio);

  Future<List<Map<String, dynamic>>> list() => request(() async {
    final response = await dio.get(
      '/transactions',
      queryParameters: const {'per_page': 100},
    );
    return paginatedItemsOf(
      response,
      endpoint: '/transactions',
    ).map(_withItemRows).toList();
  });

  Future<Map<String, dynamic>> create(Map<String, Object?> body) =>
      request(() async {
        final response = await dio.post('/transactions', data: body);
        return _withItemRows(
          mapOf(
            dataOf(response, endpoint: '/transactions'),
            context: 'data /transactions',
          ),
        );
      });

  Future<Map<String, dynamic>> cancel(int id, String reason) =>
      request(() async {
        final response = await dio.post(
          '/transactions/$id/cancel',
          data: {'cancel_reason': reason},
        );
        return _withItemRows(
          mapOf(
            dataOf(response, endpoint: '/transactions/$id/cancel'),
            context: 'data /transactions/$id/cancel',
          ),
        );
      });

  Map<String, dynamic> _withItemRows(Map<String, dynamic> transaction) {
    transaction['items'] = listOf(
      transaction['items'],
      context: 'data transaksi.items',
    );
    return transaction;
  }
}
