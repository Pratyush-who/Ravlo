import 'package:daily_mind/core/config/app_config.dart';
import 'package:daily_mind/core/errors/app_exception.dart';
import 'package:dio/dio.dart';

/// Centralized HTTP client for the Daily Mind Go backend.
///
/// Unwraps the backend `{ data, error, request_id }` envelope and maps all
/// failures into [AppException].
class ApiClient {
  ApiClient({
    required AppConfig config,
    required String? Function() installationIdProvider,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: config.apiBaseUrl,
            connectTimeout: config.requestTimeout,
            receiveTimeout: config.requestTimeout,
            sendTimeout: config.requestTimeout,
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final installationId = installationIdProvider();
          if (installationId != null && installationId.isNotEmpty) {
            options.headers['X-Installation-ID'] = installationId;
          }
          handler.next(options);
        },
      ),
    );
  }

  final Dio _dio;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _request(
      () => _dio.get<dynamic>(path, queryParameters: queryParameters),
    );
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
  }) async {
    return _request(() => _dio.post<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Object? data,
  }) async {
    return _request(() => _dio.put<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
  }) async {
    return _request(() => _dio.patch<dynamic>(path, data: data));
  }

  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() send,
  ) async {
    try {
      final response = await send();
      final body = response.data;
      if (body is Map<String, dynamic>) {
        final error = body['error'];
        if (error is Map<String, dynamic>) {
          throw AppException(
            code: error['code'] as String? ?? 'api_error',
            message: error['message'] as String? ?? 'Request failed.',
            statusCode: response.statusCode,
            requestId: body['request_id'] as String?,
          );
        }
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          return data;
        }
        return {'value': data};
      }
      throw AppException(
        code: 'invalid_response',
        message: 'Unexpected response format from server.',
        statusCode: response.statusCode,
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  AppException _mapDioError(DioException e) {
    final response = e.response;
    if (response?.data is Map<String, dynamic>) {
      final body = response!.data as Map<String, dynamic>;
      final err = body['error'];
      if (err is Map<String, dynamic>) {
        return AppException(
          code: err['code'] as String? ?? 'api_error',
          message: err['message'] as String? ?? 'Server returned an error.',
          statusCode: response.statusCode,
          requestId: body['request_id'] as String?,
        );
      }
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const AppException(
          code: 'timeout',
          message: 'The server took too long to respond.',
        );
      case DioExceptionType.connectionError:
        return const AppException(
          code: 'network_error',
          message: 'Unable to reach Daily Mind API. Check your connection.',
        );
      default:
        return AppException(
          code: 'network_error',
          message: e.message ?? 'Network request failed.',
          statusCode: response?.statusCode,
        );
    }
  }
}
