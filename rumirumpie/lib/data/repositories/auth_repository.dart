import 'api_repository.dart';

class AuthRepository extends ApiRepository {
  AuthRepository(super.dio);

  Future<Map<String, dynamic>> login(String username, String password) =>
      request(() async {
        final response = await dio.post(
          '/login',
          data: {'username': username, 'password': password},
        );
        return mapOf(
          dataOf(response, endpoint: '/login'),
          context: 'data /login',
        );
      });

  Future<Map<String, dynamic>> me() => request(() async {
    final response = await dio.get('/me');
    return mapOf(dataOf(response, endpoint: '/me'), context: 'data /me');
  });

  Future<void> logout() => request(() async {
    await dio.post('/logout');
  });
}
