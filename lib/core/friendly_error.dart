import 'dart:async';
import 'dart:io';

/// Tukar ralat mentah kepada mesej mesra pengguna (BM).
String friendlyError(Object? error) {
  if (error is SocketException || error is TimeoutException) {
    return 'Tiada sambungan internet. Sila cuba lagi.';
  }
  return 'Sesuatu tidak kena. Sila cuba lagi.';
}
