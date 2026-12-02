import 'api_repository.dart';
import '../../pos_models.dart';

class ReportRepository extends ApiRepository {
  ReportRepository(super.dio);

  Future<Map<String, dynamic>> daily() => request(() async {
    final response = await dio.get('/reports/daily');
    final report = mapOf(
      dataOf(response, endpoint: '/reports/daily'),
      context: 'data /reports/daily',
    );
    report['top_products'] = listOf(
      report['top_products'],
      context: 'data /reports/daily.top_products',
    ).map((row) => {...row, 'quantity': parseApiInt(row['quantity'])}).toList();
    report['revenue'] = parseApiInt(report['revenue']);
    report['transaction_count'] = parseApiInt(report['transaction_count']);
    return report;
  });

  Future<List<Map<String, dynamic>>> sales(String range) => request(() async {
    final response = await dio.get(
      '/reports/sales',
      queryParameters: {'range': range},
    );
    final report = mapOf(
      dataOf(response, endpoint: '/reports/sales'),
      context: 'data /reports/sales',
    );
    return listOf(report['days'], context: 'data /reports/sales.days').map((
      row,
    ) {
      return {
        ...row,
        'revenue': parseApiInt(row['revenue']),
        'transaction_count': parseApiInt(row['transaction_count']),
      };
    }).toList();
  });
}
