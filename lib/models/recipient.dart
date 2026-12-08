import 'db_id.dart';

class Recipient {
  final String id;
  final String name;
  final String phoneNumber;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Recipient({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.createdAt,
    this.updatedAt,
  });

  /// Melontar FormatException kalau lat/lng null atau rosak.
  factory Recipient.fromMap(Map<String, dynamic> map) {
    return Recipient(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      phoneNumber: (map['phone_number'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      latitude: (map['latitude'] is num)
          ? (map['latitude'] as num).toDouble()
          : double.parse(map['latitude'].toString()),
      longitude: (map['longitude'] is num)
          ? (map['longitude'] as num).toDouble()
          : double.parse(map['longitude'].toString()),
      createdAt: parseDateTime(map['created_at']),
      updatedAt: parseDateTime(map['updated_at']),
    );
  }

  /// Versi selamat untuk senarai: pulang null (bukan lontar) kalau baris
  /// rosak, supaya satu baris buruk tidak menggagalkan seluruh senarai.
  static Recipient? tryFromMap(Map<String, dynamic> map) {
    try {
      final item = Recipient.fromMap(map);
      if (item.id.isEmpty ||
          !item.latitude.isFinite ||
          !item.longitude.isFinite) {
        return null;
      }
      return item;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'name': name,
      'phone_number': phoneNumber,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  Map<String, dynamic> toUpdateMap() {
    return {
      'name': name,
      'phone_number': phoneNumber,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Recipient copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    String? address,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Recipient(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
