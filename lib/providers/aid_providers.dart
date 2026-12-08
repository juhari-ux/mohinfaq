import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/data_exception.dart';
import '../models/aid_package.dart';
import '../models/aid_record.dart';
import '../models/db_id.dart';
import 'auth_providers.dart';
import 'package_providers.dart'
    show packageCountsProvider, stockSummaryProvider;
import 'recipient_providers.dart' show supabaseClientProvider;

const String kAidDuplicateMessage =
    'Penerima ini sudah menerima bantuan dalam aktiviti ini.';

DataException _aidError(PostgrestException e) {
  switch (e.code) {
    case '23505':
      return const DataException(kAidDuplicateMessage);
    case '42501':
      return const DataException('Anda tiada kebenaran untuk tindakan ini.');
    case '23514':
      return const DataException(
          'Pakej mesti dari aktiviti yang sama dengan rekod bantuan.');
    case '23503':
      return const DataException('Pakej yang dipilih tidak lagi wujud.');
    default:
      return const DataException(
          'Operasi rekod bantuan gagal. Sila cuba lagi.');
  }
}

/// Rekod bantuan bersama pakej (dan isinya) yang diberi.
/// Isi pakej dibaca dari snapshot (aid_record_package_items), bukan isi semasa.
const String kAidRecordSelect =
    '*, aid_record_packages(package_id, quantity, aid_packages(id, activity_id, name), aid_record_package_items(item_id, item_name, unit, quantity))';

/// Satu sumbangan dalam senarai terkini sesebuah aktiviti.
class ActivityContribution {
  final AidRecord record;
  final String recipientName;
  const ActivityContribution(
      {required this.record, required this.recipientName});
}

/// Rekod bantuan hanya boleh dibaca/ditulis oleh editor/admin (RLS).
class AidRepository {
  AidRepository(this._client);
  final SupabaseClient _client;

  Future<List<AidRecord>> forRecipient(String recipientId) async {
    final res = await _client
        .from(AppConstants.tableAidRecords)
        .select(kAidRecordSelect)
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

  /// Sumbangan terkini dalam aktiviti (terbaru dulu, had [limit]).
  Future<List<ActivityContribution>> recentForActivity(String activityId,
      {int limit = 20}) async {
    final res = await _client
        .from(AppConstants.tableAidRecords)
        .select('*, recipients(name)')
        .eq('activity_id', dbId(activityId))
        .order('given_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit);
    final list = <ActivityContribution>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final rec = AidRecord.tryFromMap(e);
      if (rec == null) continue;
      final r = e['recipients'];
      list.add(ActivityContribution(
          record: rec,
          recipientName: r is Map ? (r['name'] ?? '').toString() : ''));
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

  /// Ganti set pakej bagi satu rekod melalui RPC `set_aid_packages`.
  Future<void> setPackages(
      String aidRecordId, List<AidRecordPackage> packages) async {
    try {
      await _client.rpc('set_aid_packages', params: {
        'p_aid_record_id': dbId(aidRecordId),
        'p_packages': [for (final p in packages) p.toRpcMap()],
      });
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
  }

  /// Simpan rekod. Jika jenis 'pakej', pakej disimpan selepas insert; kalau
  /// langkah pakej gagal, rekod yang baru dicipta dibuang supaya tidak
  /// tinggal rekod tanpa pakej.
  Future<AidRecord> insert(AidRecord record) async {
    final AidRecord created;
    try {
      final res = await _client
          .from(AppConstants.tableAidRecords)
          .insert(record.toInsertMap())
          .select('*')
          .single();
      created = AidRecord.fromMap(res);
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
    if (record.aidType != 'pakej') return created;
    try {
      await setPackages(created.id, record.packages);
    } catch (_) {
      try {
        await _client
            .from(AppConstants.tableAidRecords)
            .delete()
            .eq('id', dbId(created.id));
      } catch (_) {}
      rethrow;
    }
    return created.copyWith(packages: record.packages);
  }

  /// [replacePackages]: paksa panggil RPC walaupun jenis bukan 'pakej'
  /// (untuk membuang pakej lama bila jenis ditukar).
  Future<AidRecord> update(AidRecord record,
      {bool replacePackages = false}) async {
    final AidRecord updated;
    try {
      final res = await _client
          .from(AppConstants.tableAidRecords)
          .update(record.toUpdateMap())
          .eq('id', dbId(record.id))
          .select('*')
          .single();
      updated = AidRecord.fromMap(res);
    } on PostgrestException catch (e) {
      throw _aidError(e);
    }
    final isPackage = record.aidType == 'pakej';
    if (isPackage || replacePackages) {
      await setPackages(updated.id, isPackage ? record.packages : const []);
    }
    return updated.copyWith(packages: isPackage ? record.packages : const []);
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

/// 20 sumbangan terkini dalam aktiviti (id aktiviti), dengan nama penerima.
final activityRecentAidProvider =
    FutureProvider.family<List<ActivityContribution>, String>(
        (ref, activityId) {
  return ref.watch(aidRepositoryProvider).recentForActivity(activityId);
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
    _ref.invalidate(activityRecentAidProvider);
    // Ringkasan stok aktiviti bergantung pada pakej yang diberi.
    _ref.invalidate(stockSummaryProvider);
    _ref.invalidate(packageCountsProvider);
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

  Future<AidRecord?> update(AidRecord record,
      {bool replacePackages = false}) async {
    state = const AsyncLoading();
    try {
      final r = await _ref
          .read(aidRepositoryProvider)
          .update(record, replacePackages: replacePackages);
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
