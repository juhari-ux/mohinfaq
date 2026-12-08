import 'aid_package.dart';
import 'db_id.dart';

/// Label BM untuk nilai yang dibenarkan pangkalan data.
const Map<String, String> kAidTypes = {
  'tunai': 'Tunai',
  'barang': 'Barang',
  'makanan': 'Makanan',
  'pakej': 'Pakej',
  'lain': 'Lain-lain',
};

const Map<String, String> kHousingTypes = {
  'sendiri': 'Rumah sendiri',
  'sewa': 'Rumah sewa',
  'kampung': 'Rumah kampung',
  'lain': 'Lain-lain',
};

const Map<String, String> kAidTags = {
  'oku': 'OKU',
  'warga_emas': 'Warga emas',
  'ibu_tunggal': 'Ibu tunggal',
  'yatim': 'Yatim',
  'pesakit': 'Pesakit',
};

const Object _unset = Object();

class AidRecord {
  final String id;
  final String activityId;
  final String recipientId;
  final String? aidType;
  final double? amountRm;
  final int? householdSize;
  final double? monthlyIncomeRm;
  final String? housing;
  final List<String> tags;
  final String? notes;
  final DateTime? givenAt;

  /// Pakej yang diberi (jenis 'pakej'); disimpan melalui RPC set_aid_packages.
  final List<AidRecordPackage> packages;

  const AidRecord({
    this.id = '',
    required this.activityId,
    required this.recipientId,
    this.aidType,
    this.amountRm,
    this.householdSize,
    this.monthlyIncomeRm,
    this.housing,
    this.tags = const [],
    this.notes,
    this.givenAt,
    this.packages = const [],
  });

  factory AidRecord.fromMap(Map<String, dynamic> map) {
    final id = (map['id'] ?? '').toString();
    final activityId = (map['activity_id'] ?? '').toString();
    final recipientId = (map['recipient_id'] ?? '').toString();
    if (id.isEmpty || activityId.isEmpty || recipientId.isEmpty) {
      throw const FormatException('Rekod bantuan tidak lengkap');
    }
    final rawTags = map['tags'];
    return AidRecord(
      id: id,
      activityId: activityId,
      recipientId: recipientId,
      aidType: map['aid_type']?.toString(),
      amountRm: parseNum(map['amount_rm']),
      householdSize: parseInt(map['household_size']),
      monthlyIncomeRm: parseNum(map['monthly_income_rm']),
      housing: map['housing']?.toString(),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList()
          : const <String>[],
      notes: map['notes']?.toString(),
      givenAt: parseDateTime(map['given_at']),
      packages: [
        if (map['aid_record_packages'] is List)
          for (final e in map['aid_record_packages'] as List)
            if (e is Map<String, dynamic>) AidRecordPackage.fromMap(e),
      ],
    );
  }

  static AidRecord? tryFromMap(Map<String, dynamic> map) {
    try {
      return AidRecord.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toInsertMap() => {
        'activity_id': dbId(activityId),
        'recipient_id': dbId(recipientId),
        ..._editable(),
      };

  /// Aktiviti dan penerima tidak diubah semasa kemas kini.
  Map<String, dynamic> toUpdateMap() => _editable();

  Map<String, dynamic> _editable() => {
        'aid_type': aidType,
        'amount_rm': amountRm,
        'household_size': householdSize,
        'monthly_income_rm': monthlyIncomeRm,
        'housing': housing,
        'tags': tags,
        'notes': emptyToNull(notes),
        if (givenAt != null) 'given_at': givenAt!.toUtc().toIso8601String(),
      };

  /// Medan pilihan: tidak diberi = kekal, `null` = kosongkan.
  AidRecord copyWith({
    String? id,
    String? activityId,
    String? recipientId,
    Object? aidType = _unset,
    Object? amountRm = _unset,
    Object? householdSize = _unset,
    Object? monthlyIncomeRm = _unset,
    Object? housing = _unset,
    List<String>? tags,
    Object? notes = _unset,
    Object? givenAt = _unset,
    List<AidRecordPackage>? packages,
  }) {
    return AidRecord(
      id: id ?? this.id,
      activityId: activityId ?? this.activityId,
      recipientId: recipientId ?? this.recipientId,
      aidType: identical(aidType, _unset) ? this.aidType : aidType as String?,
      amountRm:
          identical(amountRm, _unset) ? this.amountRm : amountRm as double?,
      householdSize: identical(householdSize, _unset)
          ? this.householdSize
          : householdSize as int?,
      monthlyIncomeRm: identical(monthlyIncomeRm, _unset)
          ? this.monthlyIncomeRm
          : monthlyIncomeRm as double?,
      housing: identical(housing, _unset) ? this.housing : housing as String?,
      tags: tags ?? this.tags,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      givenAt: identical(givenAt, _unset) ? this.givenAt : givenAt as DateTime?,
      packages: packages ?? this.packages,
    );
  }
}
