import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/data_exception.dart';
import '../models/aid_record.dart';
import '../models/db_id.dart';
import 'auth_providers.dart';
import 'recipient_providers.dart' show supabaseClientProvider;

const String kAidDuplicateMessage =
    'Penerima ini sudah menerima bantuan dalam aktiviti ini.';

DataException _aidError(PostgrestException e) {
  switch (e.code) {
    case '23505':
      return const DataException(kAidDuplicateMessage);
    case '42501':
      return const DataException('Anda tiada kebenaran untuk tindakan ini.');
    default:
      return const DataException(
          'Operasi rekod bantuan gagal. Sila cuba lagi.');
  }
}

/// Rekod bantuan hanya boleh dibaca/ditulis oleh editor/admin (RLS).
class AidRepository {
  AidRepository(this._client);
  final SupabaseClient _client;

  Future<List<AidRecord>> forRecipient(String recipientId) async {
    final res = await _client
        .from(AppConstants.tableAidRecords)
        .select('*')
        .eq('recipient_id', dbId(recipientId))
        .order('given_at', ascending: false);

    final list = <AidRecord>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = AidRecord.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  /// Id penerima yang sudah dapat bantuan dalam aktiviti ini.
  Future<Set<String>> recipientIdsForActivity(String activityId) async {
    final res = await _client
        .from(AppConstants.tableAidRecords)
        .select('recipient_id')
        .eq('activity_id', dbId(activityId));

    return {
      for (final e in (res as List))
        if (e is Map<String, dynamic> && e['recipient_id'] != null)
          e['recipient_id'].toString(),
    };
  }

  /// Bilangan rekod bantuan bagi setiap penerima (semua aktiviti).
  Future<Map<String, int>> countsByRecipient() async {
    final res =
        await _client.from(AppConstants.tableAidRecords).select('recipient_id');

    final counts = <String, int>{};
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic> || e['recipient_id'] == null) continue;
      final id = e['recipient_id'].toString();
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  }

  Future<AidRecord> insert(AidRecord record) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidRecords)
          .insert(record.toInsertMap())
          .select('*')
          .single();
      return AidRecord.fromMap(res);
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
  }

  Future<AidRecord> update(AidRecord record) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidRecords)
          .update(record.toUpdateMap())
          .eq('id', dbId(record.id))
          .select('*')
          .single();
      return AidRecord.fromMap(res);
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
  }

  Future<void> delete(String id) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidRecords)
          .delete()
          .eq('id', dbId(id))
          .select('id');
      if ((res as List).isEmpty) {
        throw const DataException(
          'Tiada rekod dipadam (tiada kebenaran atau rekod tidak wujud).',
        );
      }
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
  }
}

final aidRepositoryProvider = Provider<AidRepository>((ref) {
  return AidRepository(ref.watch(supabaseClientProvider));
});

/// Sejarah bantuan seorang penerima (id penerima).
final aidHistoryProvider =
    FutureProvider.family<List<AidRecord>, String>((ref, recipientId) {
  return ref.watch(aidRepositoryProvider).forRecipient(recipientId);
});

/// Id penerima yang sudah dapat bantuan dalam aktiviti (id aktiviti).
final aidRecipientIdsProvider =
    FutureProvider.family<Set<String>, String>((ref, activityId) {
  return ref.watch(aidRepositoryProvider).recipientIdsForActivity(activityId);
});

/// Bilangan bantuan setiap penerima. Kosong jika bukan editor/admin.
final aidCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  if (profile == null || !profile.canEdit) return const <String, int>{};
  return ref.watch(aidRepositoryProvider).countsByRecipient();
});

class AidActionController extends StateNotifier<AsyncValue<void>> {
  AidActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  void _invalidateAll() {
    _ref.invalidate(aidHistoryProvider);
    _ref.invalidate(aidRecipientIdsProvider);
    _ref.invalidate(aidCountsProvider);
  }

  Future<AidRecord?> insert(AidRecord record) async {
    state = const AsyncLoading();
    try {
      final r = await _ref.read(aidRepositoryProvider).insert(record);
      _invalidateAll();
      state = const AsyncData(null);
      return r;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<AidRecord?> update(AidRecord record) async {
    state = const AsyncLoading();
    try {
      final r = await _ref.read(aidRepositoryProvider).update(record);
      _invalidateAll();
      state = const AsyncData(null);
      return r;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<bool> delete(String id) async {
    state = const AsyncLoading();
    try {
      await _ref.read(aidRepositoryProvider).delete(id);
      _invalidateAll();
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final aidActionControllerProvider =
    StateNotifierProvider<AidActionController, AsyncValue<void>>((ref) {
  return AidActionController(ref);
});
