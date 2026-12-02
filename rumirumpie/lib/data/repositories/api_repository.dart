import 'package:dio/dio.dart';

import '../../core/network/dio_client.dart';

abstract class ApiRepository {
  ApiRepository(this.dio);

  final Dio dio;

  Future<T> request<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Map<String, dynamic> mapOf(Object? value, {required String context}) {
    if (value is! Map) {
      throw ApiException(
        'Format respons API tidak valid: $context harus berupa objek '
        '(Map), tetapi menerima ${_typeName(value)}.',
      );
    }
    if (value.keys.any((key) => key is! String)) {
      throw ApiException(
        'Format respons API tidak valid: kunci pada $context harus berupa teks.',
      );
    }
    return Map<String, dynamic>.from(value);
  }

  List<Map<String, dynamic>> listOf(Object? value, {required String context}) {
    if (value is! List) {
      throw ApiException(
        'Format respons API tidak valid: $context harus berupa daftar '
        '(List), tetapi menerima ${_typeName(value)}.',
      );
    }
    return [
      for (var index = 0; index < value.length; index++)
        mapOf(value[index], context: '$context[$index]'),
    ];
  }

  Object? dataOf(Response<dynamic> response, {required String endpoint}) {
    final envelope = mapOf(response.data, context: 'respons $endpoint');
    if (!envelope.containsKey('data')) {
      throw ApiException(
        'Format respons API tidak valid: field "data" tidak ditemukan '
        'pada respons $endpoint.',
      );
    }
    return envelope['data'];
  }

  List<Map<String, dynamic>> paginatedItemsOf(
    Response<dynamic> response, {
    required String endpoint,
  }) {
    final data = mapOf(
      dataOf(response, endpoint: endpoint),
      context: 'data $endpoint',
    );
    if (!data.containsKey('items')) {
      throw ApiException(
        'Format respons API tidak valid: field "items" tidak ditemukan '
        'pada data $endpoint.',
      );
    }
    return listOf(data['items'], context: 'data $endpoint.items');
  }

  String _typeName(Object? value) =>
      value == null ? 'null' : value.runtimeType.toString();
}
