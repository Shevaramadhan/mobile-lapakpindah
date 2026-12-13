class ApiException implements Exception {
  final String message;

  final int? statusCode;
  final Map<String, String> fieldErrors;

  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });

  bool get isNetworkError => statusCode == null;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}
