import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'activity_providers.dart';
import 'aid_providers.dart';
import 'auth_providers.dart';

/// Id penerima yang sudah menerima bantuan dalam aktiviti semasa.
/// Kosong jika bukan editor/admin atau tiada aktiviti semasa.
final currentAidRecipientIdsProvider = FutureProvider<Set<String>>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  if (profile == null || !profile.canEdit) return const <String>{};
  final current = await ref.watch(currentActivityProvider.future);
  if (current == null) return const <String>{};
  return ref.watch(aidRecipientIdsProvider(current.id).future);
});

/// Editor atau admin (boleh melihat dan merekod bantuan).
final canEditProvider = Provider<bool>((ref) {
  return ref.watch(userProfileProvider).valueOrNull?.canEdit ?? false;
});

final isAdminProvider = Provider<bool>((ref) {
  return ref.watch(userProfileProvider).valueOrNull?.isAdmin ?? false;
});
