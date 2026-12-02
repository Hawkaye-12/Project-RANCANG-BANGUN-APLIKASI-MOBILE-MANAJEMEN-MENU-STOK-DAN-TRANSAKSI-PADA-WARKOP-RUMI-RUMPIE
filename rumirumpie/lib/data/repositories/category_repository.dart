import 'api_repository.dart';

class CategoryRepository extends ApiRepository {
  CategoryRepository(super.dio);

  Future<List<Map<String, dynamic>>> list() => request(() async {
    final response = await dio.get('/categories');
    return listOf(
      dataOf(response, endpoint: '/categories'),
      context: 'data /categories',
    );
  });

  Future<Map<String, dynamic>> create(String name) => request(() async {
    final response = await dio.post('/categories', data: {'name': name});
    return mapOf(
      dataOf(response, endpoint: '/categories'),
      context: 'data /categories',
    );
  });

  Future<Map<String, dynamic>> update(int id, String name) => request(() async {
    final response = await dio.put('/categories/$id', data: {'name': name});
    return mapOf(
      dataOf(response, endpoint: '/categories/$id'),
      context: 'data /categories/$id',
    );
  });

  Future<void> delete(int id) => request(() async {
    await dio.delete('/categories/$id');
  });
}
