import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'activity_providers.dart';
import 'aid_status_providers.dart';

/// Destinasi bar navigasi bawah.
enum AppTab {
  sumbangan('Sumbangan'),
  penerima('Penerima'),
  pakej('Pakej'),
  aktiviti('Aktiviti'),
  laporan('Laporan');

  const AppTab(this.label);
  final String label;
}

/// Tab yang kelihatan ikut peranan (tab tanpa akses disoro, bukan dikelabu).
/// anon/pending: Penerima, Laporan. Editor: + Sumbangan. Admin: semua.
List<AppTab> tabsForRole({required bool canEdit, required bool isAdmin}) {
  if (isAdmin) return AppTab.values.toList();
  if (canEdit) return const [AppTab.sumbangan, AppTab.penerima, AppTab.laporan];
  return const [AppTab.penerima, AppTab.laporan];
}

final visibleTabsProvider = Provider<List<AppTab>>((ref) {
  return tabsForRole(
    canEdit: ref.watch(canEditProvider),
    isAdmin: ref.watch(isAdminProvider),
  );
});

/// Permintaan tukar tab dari skrin lain (cth. "Urus pakej aktiviti ini").
/// Shell memakainya lalu menetapkan semula kepada null.
final tabRequestProvider = StateProvider<AppTab?>((ref) => null);

/// Aktiviti dipilih dalam tab Pakej dan Laporan; null = aktiviti semasa.
final selectedActivityIdProvider = StateProvider<String?>((ref) => null);

/// Id aktiviti yang sedang dipaparkan (dipilih, atau semasa).
final effectiveActivityIdProvider = Provider<String?>((ref) {
  final selected = ref.watch(selectedActivityIdProvider);
  if (selected != null) return selected;
  return ref.watch(currentActivityProvider).valueOrNull?.id;
});
