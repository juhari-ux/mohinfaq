/// Ralat lapisan data dengan mesej BM yang selamat dipaparkan kepada pengguna.
class DataException implements Exception {
  const DataException(this.message);
  final String message;

  @override
  String toString() => message;
}
