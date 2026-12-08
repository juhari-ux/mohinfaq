const Object _unset = Object();

class Infaq {
  final String id;
  final String name;
  final String phoneNumber;
  final String address;
  final String? remark;
  final double latitude;
  final double longitude;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Infaq({
    required this.id,
    required this.name,
    required this.phoneNumber,
    required this.address,
    this.remark,
    required this.latitude,
    required this.longitude,
    this.createdAt,
    this.updatedAt,
  });

  factory Infaq.fromMap(Map<String, dynamic> map) {
    DateTime? parseDt(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse(v.toString());
    }

    return Infaq(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      phoneNumber: (map['phone_number'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      remark: map['remark']?.toString(),
      latitude: (map['latitude'] is num)
          ? (map['latitude'] as num).toDouble()
          : double.parse(map['latitude'].toString()),
      longitude: (map['longitude'] is num)
          ? (map['longitude'] as num).toDouble()
          : double.parse(map['longitude'].toString()),
      createdAt: parseDt(map['created_at']),
      updatedAt: parseDt(map['updated_at']),
    );
  }

  /// Versi selamat untuk senarai: pulang null (bukan lontar) kalau baris
  /// rosak, supaya satu baris buruk tidak menggagalkan seluruh senarai.
  static Infaq? tryFromMap(Map<String, dynamic> map) {
    try {
      final item = Infaq.fromMap(map);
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
      'remark': remark,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  Map<String, dynamic> toUpdateMap() {
    return {
      'name': name,
      'phone_number': phoneNumber,
      'address': address,
      'remark': remark,
      'latitude': latitude,
      'longitude': longitude,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Infaq copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    String? address,
    Object? remark = _unset,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Infaq(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      address: address ?? this.address,
      remark: identical(remark, _unset) ? this.remark : remark as String?,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
