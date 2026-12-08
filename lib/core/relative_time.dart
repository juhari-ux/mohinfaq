/// Tarikh relatif dalam BM, cth. "2 hari lalu".
String relativeTimeBm(DateTime? dt, {DateTime? now}) {
  if (dt == null) return '-';
  final n = now ?? DateTime.now();
  final diff = n.difference(dt.toLocal());
  if (diff.isNegative || diff.inSeconds < 60) return 'Baru sahaja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} minit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  if (diff.inDays < 30) return '${diff.inDays ~/ 7} minggu lalu';
  if (diff.inDays < 365) return '${diff.inDays ~/ 30} bulan lalu';
  return '${diff.inDays ~/ 365} tahun lalu';
}

const _bulan = [
  'Jan',
  'Feb',
  'Mac',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Ogo',
  'Sep',
  'Okt',
  'Nov',
  'Dis',
];

/// Tarikh penuh ringkas, cth. "8 Dis 2026".
String formatDateBm(DateTime? dt) {
  if (dt == null) return '-';
  final d = dt.toLocal();
  return '${d.day} ${_bulan[d.month - 1]} ${d.year}';
}
