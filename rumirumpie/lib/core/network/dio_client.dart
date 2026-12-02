import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/api_config.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.errors = const {}, this.statusCode});

  final String message;
  final Map<String, List<String>> errors;
  final int? statusCode;

  factory ApiException.fromDio(DioException exception) {
    final body = exception.response?.data;
    if (body is Map) {
      final rawErrors = body['errors'];
      final errors = <String, List<String>>{};
      if (rawErrors is Map) {
        for (final entry in rawErrors.entries) {
          final value = entry.value;
          errors[entry.key.toString()] = value is List
              ? value.map((item) => item.toString()).toList()
              : [value.toString()];
        }
      }
      final message = body['message']?.toString();
      if (message != null && message.isNotEmpty) {
        return ApiException(
          message,
          errors: errors,
          statusCode: exception.response?.statusCode,
        );
      }
    }

    return ApiException(
      exception.response == null
          ? 'Tidak dapat terhubung ke server. Periksa jaringan dan URL API.'
          : 'Permintaan gagal (${exception.response?.statusCode ?? 0}).',
      statusCode: exception.response?.statusCode,
    );
  }

  @override
  String toString() {
    final details = errors.values.expand((messages) => messages).toList();
    return details.isEmpty ? message : '$message\n${details.join('\n')}';
  }
}

class DioClient {
  DioClient({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: const {'Accept': 'application/json'},
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers['Accept'] = 'application/json';
          final token = await this.storage.read(key: ApiConfig.tokenKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.endsWith('/login')) {
            await this.storage.delete(key: ApiConfig.tokenKey);
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final FlutterSecureStorage storage;
  late final Dio dio;
  void Function()? onUnauthorized;
}
