import 'db_id.dart';

/// Unit yang dibenarkan semasa menambah item pakej.
const List<String> kPackageUnits = [
  'kg',
  'g',
  'liter',
  'ml',
  'paket',
  'botol',
  'tin',
  'kotak',
  'unit',
];

/// Had bilangan satu pakej dalam satu rekod bantuan (ikut DB: 1 hingga 20).
const int kMaxPackageQuantity = 20;

/// Format nombor tanpa sifar tidak perlu: 10.00 -> "10", 0.5 -> "0.5".
String formatQty(num v) {
  final d = v.toDouble();
  if (d == d.roundToDouble()) return d.toInt().toString();
  var s = d.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  return s.endsWith('.') ? s.substring(0, s.length - 1) : s;
}

/// Item induk dalam katalog (jadual aid_items).
class AidItem {
  final String id;
  final String name;
  final String unit;
  final DateTime? archivedAt;

  const AidItem({
    this.id = '',
    required this.name,
    required this.unit,
    this.archivedAt,
  });

  bool get isArchived => archivedAt != null;

  factory AidItem.fromMap(Map<String, dynamic> map) => AidItem(
        id: (map['id'] ?? '').toString(),
        name: (map['name'] ?? '').toString(),
        unit: (map['unit'] ?? '').toString(),
        archivedAt: parseDateTime(map['archived_at']),
      );

  static AidItem? tryFromMap(Map<String, dynamic> map) {
    try {
      final i = AidItem.fromMap(map);
      return i.id.isEmpty ? null : i;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toInsertMap() =>
      {'name': name.trim(), 'unit': unit.trim()};
}

class AidPackageItem {
  final String id;
  final String packageId;
  final String itemId;

  /// Dari embed aid_items (atau snapshot rekod bantuan).
  final AidItem? item;
  final double quantity;
  final int sortOrder;

  const AidPackageItem({
    this.id = '',
    this.packageId = '',
    required this.itemId,
    this.item,
    required this.quantity,
    this.sortOrder = 0,
  });

  String get itemName => item?.name ?? '';
  String get unit => item?.unit ?? '';

  factory AidPackageItem.fromMap(Map<String, dynamic> map) {
    final raw = map['aid_items'];
    return AidPackageItem(
      id: (map['id'] ?? '').toString(),
      packageId: (map['package_id'] ?? '').toString(),
      itemId: (map['item_id'] ?? '').toString(),
      item: raw is Map<String, dynamic> ? AidItem.tryFromMap(raw) : null,
      quantity: parseNum(map['quantity']) ?? 0,
      sortOrder: parseInt(map['sort_order']) ?? 0,
    );
  }

  /// Baris snapshot aid_record_package_items (nama dan unit disalin semasa diberi).
  factory AidPackageItem.fromSnapshot(Map<String, dynamic> map) {
    final itemId = (map['item_id'] ?? '').toString();
    return AidPackageItem(
      packageId: (map['package_id'] ?? '').toString(),
      itemId: itemId,
      item: AidItem(
        id: itemId,
        name: (map['item_name'] ?? '').toString(),
        unit: (map['unit'] ?? '').toString(),
      ),
      quantity: parseNum(map['quantity']) ?? 0,
    );
  }

  /// "beras 10 kg"
  String get label => '$itemName ${formatQty(quantity)} $unit';

  Map<String, dynamic> toInsertMap(String forPackageId) => {
        'package_id': dbId(forPackageId),
        'item_id': dbId(itemId),
        'quantity': quantity,
        'sort_order': sortOrder,
      };

  Map<String, dynamic> toUpdateMap() => {
        'item_id': dbId(itemId),
        'quantity': quantity,
      };
}

class AidPackage {
  final String id;
  final String activityId;
  final String name;
  final String? notes;
  final int sortOrder;
  final List<AidPackageItem> items;

  const AidPackage({
    this.id = '',
    this.activityId = '',
    required this.name,
    this.notes,
    this.sortOrder = 0,
    this.items = const [],
  });

  factory AidPackage.fromMap(Map<String, dynamic> map) {
    final id = (map['id'] ?? '').toString();
    if (id.isEmpty) throw const FormatException('Pakej tanpa id');
    final rawItems = map['aid_package_items'];
    final items = <AidPackageItem>[
      if (rawItems is List)
        for (final e in rawItems)
          if (e is Map<String, dynamic>) AidPackageItem.fromMap(e),
    ]..sort((a, b) {
        final c = a.sortOrder.compareTo(b.sortOrder);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    return AidPackage(
      id: id,
      activityId: (map['activity_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      notes: map['notes']?.toString(),
      sortOrder: parseInt(map['sort_order']) ?? 0,
      items: items,
    );
  }

  static AidPackage? tryFromMap(Map<String, dynamic> map) {
    try {
      return AidPackage.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  /// Isi seunit pakej: "beras 10 kg, minyak masak 1 liter".
  String get itemsSummary => items.map((i) => i.label).join(', ');
}

/// Satu pakej dalam rekod bantuan beserta bilangannya.
/// [items] ialah snapshot isi pakej semasa diberi (bukan isi pakej semasa).
class AidRecordPackage {
  final String packageId;
  final int quantity;
  final AidPackage? package;
  final List<AidPackageItem> items;

  const AidRecordPackage({
    required this.packageId,
    required this.quantity,
    this.package,
    this.items = const [],
  });

  factory AidRecordPackage.fromMap(Map<String, dynamic> map) {
    final raw = map['aid_packages'];
    final snap = map['aid_record_package_items'];
    final items = <AidPackageItem>[
      if (snap is List)
        for (final e in snap)
          if (e is Map<String, dynamic>) AidPackageItem.fromSnapshot(e),
    ]..sort((a, b) => a.itemName.compareTo(b.itemName));
    return AidRecordPackage(
      packageId: (map['package_id'] ?? '').toString(),
      quantity: parseInt(map['quantity']) ?? 1,
      package: raw is Map<String, dynamic> ? AidPackage.tryFromMap(raw) : null,
      items: items,
    );
  }

  Map<String, dynamic> toRpcMap() => {
        'package_id': dbId(packageId),
        'quantity': quantity,
      };

  /// "Pakej A x2: beras 10 kg, minyak masak 1 liter" (dari snapshot)
  String describe() {
    final name = package?.name ?? 'Pakej';
    final summary = items.map((i) => i.label).join(', ');
    return summary.isEmpty ? '$name x$quantity' : '$name x$quantity: $summary';
  }
}

/// Baris ringkasan stok: jumlah setiap barang dalam satu aktiviti.
class StockLine {
  final String itemId;
  final String itemName;
  final String unit;
  final double total;
  const StockLine(
      {this.itemId = '',
      required this.itemName,
      required this.unit,
      required this.total});

  factory StockLine.fromMap(Map<String, dynamic> m) => StockLine(
        itemId: (m['item_id'] ?? '').toString(),
        itemName: (m['item_name'] ?? '').toString(),
        unit: (m['unit'] ?? '').toString(),
        total: parseNum(m['total_quantity']) ?? 0,
      );
}

/// Bilangan pakej yang telah diberi dalam satu aktiviti.
class PackageCount {
  final String packageId;
  final String name;
  final int total;
  const PackageCount(
      {required this.packageId, required this.name, required this.total});

  factory PackageCount.fromMap(Map<String, dynamic> m) => PackageCount(
        packageId: (m['package_id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        total: parseInt(m['total']) ?? 0,
      );
}
