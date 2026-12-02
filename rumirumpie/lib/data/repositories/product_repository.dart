import 'dart:convert';

import 'package:dio/dio.dart';

import '../../core/network/dio_client.dart';
import 'api_repository.dart';

class ProductRepository extends ApiRepository {
  ProductRepository(super.dio);

  Future<List<Map<String, dynamic>>> list() => request(() async {
    final response = await dio.get(
      '/products',
      queryParameters: const {'per_page': 100},
    );
    return paginatedItemsOf(response, endpoint: '/products');
  });

  Future<Map<String, dynamic>> save({
    required bool create,
    required int? id,
    required Map<String, Object?> fields,
    String? imageData,
  }) => request(() async {
    final formFields = <String, dynamic>{...fields};
    if (!create) formFields['_method'] = 'PUT';
    if (formFields['is_active'] is bool) {
      formFields['is_active'] = formFields['is_active'] == true ? 1 : 0;
    }
    final form = FormData.fromMap(formFields);
    if (imageData != null && !imageData.startsWith('http')) {
      final bytes = base64Decode(imageData);
      final png =
          bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47;
      form.files.add(
        MapEntry(
          'image',
          MultipartFile.fromBytes(
            bytes,
            filename: png ? 'product.png' : 'product.jpg',
          ),
        ),
      );
    }
    final response = create
        ? await dio.post('/products', data: form)
        : await dio.post('/products/$id', data: form);
    return mapOf(
      dataOf(response, endpoint: create ? '/products' : '/products/$id'),
      context: 'data produk',
    );
  });

  Future<String> delete(int id) => request(() async {
    final response = await dio.delete('/products/$id');
    final envelope = mapOf(response.data, context: 'respons /products/$id');
    if (envelope['success'] != true) {
      throw ApiException(
        envelope['message']?.toString() ?? 'Produk gagal dihapus.',
      );
    }
    return envelope['message']?.toString() ?? 'Produk berhasil dihapus.';
  });
}
