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

class AidPackageItem {
  final String id;
  final String packageId;
  final String itemName;
  final double quantity;
  final String unit;
  final int sortOrder;

  const AidPackageItem({
    this.id = '',
    this.packageId = '',
    required this.itemName,
    required this.quantity,
    required this.unit,
    this.sortOrder = 0,
  });

  factory AidPackageItem.fromMap(Map<String, dynamic> map) {
    return AidPackageItem(
      id: (map['id'] ?? '').toString(),
      packageId: (map['package_id'] ?? '').toString(),
      itemName: (map['item_name'] ?? '').toString(),
      quantity: parseNum(map['quantity']) ?? 0,
      unit: (map['unit'] ?? '').toString(),
      sortOrder: parseInt(map['sort_order']) ?? 0,
    );
  }

  /// "beras 10 kg"
  String get label => '$itemName ${formatQty(quantity)} $unit';

  Map<String, dynamic> toInsertMap(String forPackageId) => {
        'package_id': dbId(forPackageId),
        'item_name': itemName.trim(),
        'quantity': quantity,
        'unit': unit.trim(),
        'sort_order': sortOrder,
      };

  Map<String, dynamic> toUpdateMap() => {
        'item_name': itemName.trim(),
        'quantity': quantity,
        'unit': unit.trim(),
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
class AidRecordPackage {
  final String packageId;
  final int quantity;
  final AidPackage? package;

  const AidRecordPackage({
    required this.packageId,
    required this.quantity,
    this.package,
  });

  factory AidRecordPackage.fromMap(Map<String, dynamic> map) {
    final raw = map['aid_packages'];
    return AidRecordPackage(
      packageId: (map['package_id'] ?? '').toString(),
      quantity: parseInt(map['quantity']) ?? 1,
      package: raw is Map<String, dynamic> ? AidPackage.tryFromMap(raw) : null,
    );
  }

  Map<String, dynamic> toRpcMap() => {
        'package_id': dbId(packageId),
        'quantity': quantity,
      };

  /// "Pakej A x2: beras 10 kg, minyak masak 1 liter"
  String describe() {
    final name = package?.name ?? 'Pakej';
    final items = package?.itemsSummary ?? '';
    return items.isEmpty ? '$name x$quantity' : '$name x$quantity: $items';
  }
}

/// Baris ringkasan stok: jumlah setiap barang dalam satu aktiviti.
class StockLine {
  final String itemName;
  final String unit;
  final double total;
  const StockLine(
      {required this.itemName, required this.unit, required this.total});

  factory StockLine.fromMap(Map<String, dynamic> m) => StockLine(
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
