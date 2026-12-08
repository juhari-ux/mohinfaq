import 'package:geolocator/geolocator.dart';

import 'location_service.dart';

/// Hasil mendapatkan lokasi: salah satu [position] atau [error] (BM).
class LocateResult {
  const LocateResult({this.position, this.error, this.needsSettings = false});
  final Position? position;
  final String? error;
  final bool needsSettings;
}

Future<LocateResult> locateUser(LocationService loc) async {
  try {
    if (!await loc.ensureServiceEnabled()) {
      return const LocateResult(
          error: 'GPS dimatikan. Sila hidupkan Perkhidmatan Lokasi.');
    }
    final perm = await loc.ensurePermission();
    if (perm == LocationPermission.denied) {
      return const LocateResult(error: 'Kebenaran lokasi ditolak.');
    }
    if (perm == LocationPermission.deniedForever) {
      return const LocateResult(
        error:
            'Kebenaran lokasi ditolak selama-lamanya. Hidupkan dalam Tetapan.',
        needsSettings: true,
      );
    }
    final pos = await loc.getCurrentPosition().timeout(
          const Duration(seconds: 20),
        );
    return LocateResult(position: pos);
  } catch (_) {
    return const LocateResult(
        error: 'Gagal mendapatkan lokasi. Sila cuba lagi.');
  }
}
