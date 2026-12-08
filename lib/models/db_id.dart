/// Nilai id untuk dihantar ke Supabase: id jadual ialah bigint, jadi hantar
/// int bila boleh (model menyimpan id sebagai String).
Object dbId(String id) => int.tryParse(id) ?? id;

DateTime? parseDateTime(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString());
}

double? parseNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

int? parseInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

String? emptyToNull(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
