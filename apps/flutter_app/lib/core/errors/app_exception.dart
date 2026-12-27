/// Standardized application error model mapped from API, network, or local storage failures.
class AppException implements Exception {
  const AppException({
    required this.code,
    required this.message,
    this.statusCode,
    this.requestId,
  });

  final String code;
  final String message;
  final int? statusCode;
  final String? requestId;

  bool get isNetworkError => code == 'network_error' || code == 'timeout';
  bool get isNotFound => statusCode == 404 || code == 'not_found';

  @override
  String toString() => message;
}
