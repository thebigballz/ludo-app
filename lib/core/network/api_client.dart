import 'package:dio/dio.dart';
import '../constants/app_config.dart';
import '../errors/exceptions.dart';
import 'api_interceptor.dart';

class ApiClient {
  static Dio? _dio;

  static Dio get instance {
    _dio ??= _createDio();
    return _dio!;
  }

  static Dio _createDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl:        AppConfig.baseUrl,
        connectTimeout: const Duration(milliseconds: AppConfig.connectTimeout),
        receiveTimeout: const Duration(milliseconds: AppConfig.receiveTimeout),
        validateStatus: (status) => status != null && status >= 200 && status < 300,
      ),
    );

    dio.interceptors.add(ApiInterceptor());

    return dio;
  }

  static Never handleError(DioException e) {
    final statusCode = e.response?.statusCode;
    String? jsonMessage;

    if (e.response?.data is Map) {
      final data = e.response?.data as Map;
      if (data['message'] != null && data['message'].toString().isNotEmpty) {
        jsonMessage = data['message'].toString();
      } else if (data['errors'] != null && data['errors'] is Map) {
        final errors = data['errors'] as Map;
        if (errors.values.isNotEmpty && errors.values.first is List) {
          final firstList = errors.values.first as List;
          if (firstList.isNotEmpty) {
            jsonMessage = firstList.first.toString();
          }
        }
      }
    }

    const defaultServerMsg = 'Unable to reach server. Please try again in a few minutes.';

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        throw const NetworkException();

      case DioExceptionType.badResponse:
        if (statusCode == 401) throw const UnauthorizedException();
        throw ServerException(message: jsonMessage ?? defaultServerMsg, statusCode: statusCode);

      default:
        throw ServerException(message: jsonMessage ?? defaultServerMsg, statusCode: statusCode);
    }
  }
}
