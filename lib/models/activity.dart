import 'db_id.dart';

String? _dateOnly(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

const Object _unset = Object();

/// Keadaan aktiviti untuk butang "Beri sumbangan".
enum ActivityStatus { open, notStarted, ended, none }

/// Tarikh hari ini di Malaysia (UTC+8, tiada DST) sebagai tarikh sahaja.
DateTime malaysiaToday([DateTime? now]) {
  final m = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 8));
  return DateTime(m.year, m.month, m.day);
}

int _ymd(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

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

  /// Status ikut tarikh [today] (lalai: hari ini waktu Malaysia).
  /// ends_on inklusif; ends_on kosong = terbuka; starts_on kosong = tiada had mula.
  ActivityStatus statusOn([DateTime? today]) {
    final t = _ymd(today ?? malaysiaToday());
    if (startsOn != null && t < _ymd(startsOn!)) {
      return ActivityStatus.notStarted;
    }
    if (endsOn != null && t > _ymd(endsOn!)) return ActivityStatus.ended;
    return ActivityStatus.open;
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
