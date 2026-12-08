import 'db_id.dart';

String? _dateOnly(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

const Object _unset = Object();

class Activity {
  final String id;
  final String name;
  final DateTime? startsOn;
  final DateTime? endsOn;
  final String? notes;
  final bool isCurrent;

  const Activity({
    required this.id,
    required this.name,
    this.startsOn,
    this.endsOn,
    this.notes,
    this.isCurrent = false,
  });

  factory Activity.fromMap(Map<String, dynamic> map) {
    final id = (map['id'] ?? '').toString();
    if (id.isEmpty) throw const FormatException('Aktiviti tanpa id');
    return Activity(
      id: id,
      name: (map['name'] ?? '').toString(),
      startsOn: parseDateTime(map['starts_on']),
      endsOn: parseDateTime(map['ends_on']),
      notes: map['notes']?.toString(),
      isCurrent: map['is_current'] == true,
    );
  }

  static Activity? tryFromMap(Map<String, dynamic> map) {
    try {
      return Activity.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  /// is_current tidak dihantar: guna RPC set_current_activity.
  Map<String, dynamic> toInsertMap() => {
        'name': name.trim(),
        'starts_on': _dateOnly(startsOn),
        'ends_on': _dateOnly(endsOn),
        'notes': emptyToNull(notes),
      };

  Map<String, dynamic> toUpdateMap() => toInsertMap();

  /// `startsOn`, `endsOn` dan `notes`: tidak diberi = kekal, `null` = kosongkan.
  Activity copyWith({
    String? id,
    String? name,
    Object? startsOn = _unset,
    Object? endsOn = _unset,
    Object? notes = _unset,
    bool? isCurrent,
  }) {
    return Activity(
      id: id ?? this.id,
      name: name ?? this.name,
      startsOn:
          identical(startsOn, _unset) ? this.startsOn : startsOn as DateTime?,
      endsOn: identical(endsOn, _unset) ? this.endsOn : endsOn as DateTime?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      isCurrent: isCurrent ?? this.isCurrent,
    );
  }
}
