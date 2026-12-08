import 'dart:math' as math;

import '../models/recipient.dart';

/// Jarak (meter) di bawah ini dianggap lokasi yang sama.
const double kDuplicateDistanceMeters = 50;

String _digitsKey(String s) => s.replaceAll(RegExp(r'[\s\-]'), '');

String _nameKey(String s) =>
    s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');

/// Jarak haversine dalam meter.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// Penerima sedia ada yang mungkin sama: telefon sama (selepas buang ruang
/// dan sengkang), nama sama (abaikan huruf besar/kecil dan ruang), atau
/// jarak kurang 50 m. Medan kosong/null tidak dipadankan.
List<Recipient> findSimilarRecipients(
  Iterable<Recipient> all, {
  String? name,
  String? phone,
  double? lat,
  double? lng,
}) {
  final nameKey = name == null ? '' : _nameKey(name);
  final phoneKey = phone == null ? '' : _digitsKey(phone);
  final hasPos = lat != null && lng != null && lat.isFinite && lng.isFinite;

  return [
    for (final r in all)
      if ((phoneKey.isNotEmpty && _digitsKey(r.phoneNumber) == phoneKey) ||
          (nameKey.isNotEmpty && _nameKey(r.name) == nameKey) ||
          (hasPos &&
              distanceMeters(lat, lng, r.latitude, r.longitude) <
                  kDuplicateDistanceMeters))
        r,
  ];
}
