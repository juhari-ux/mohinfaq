import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/data_exception.dart';
import '../models/aid_package.dart';
import '../models/db_id.dart';
import 'recipient_providers.dart' show supabaseClientProvider;

DataException _packageError(PostgrestException e) {
  switch (e.code) {
    case '23505':
      return const DataException(
          'Nama pakej ini sudah wujud dalam aktiviti ini.');
    case '42501':
      return const DataException('Hanya admin boleh mengurus pakej.');
    case '23503':
      return const DataException(
          'Pakej ini sudah digunakan dalam rekod bantuan dan tidak boleh dipadam.');
    case '23514':
      return DataException(e.message.contains('diarkib')
          ? 'Item ini sudah diarkib dan tidak boleh ditambah ke pakej.'
          : 'Nilai pakej tidak sah. Semak semula.');
    case '22023':
      return const DataException('Aktiviti sumber dan sasaran sama.');
    default:
      return const DataException('Operasi pakej gagal. Sila cuba lagi.');
  }
}

DataException _itemError(PostgrestException e) {
  switch (e.code) {
    case '23505':
      return const DataException('Item dengan nama ini sudah wujud.');
    case '42501':
      return const DataException('Hanya admin boleh mengurus katalog item.');
    case '23503':
      return const DataException('Item ini sedang dipakai; arkibkan sahaja.');
    case '23514':
      return DataException(e.message.contains('Unit')
          ? 'Unit item yang sudah dipakai tidak boleh ditukar.'
          : 'Nilai item tidak sah. Semak semula.');
    default:
      return const DataException('Operasi item gagal. Sila cuba lagi.');
  }
}

class PackageRepository {
  PackageRepository(this._client);
  final SupabaseClient _client;

  /// Pakej sesebuah aktiviti bersama itemnya.
  Future<List<AidPackage>> forActivity(String activityId) async {
    final res = await _client
        .from(AppConstants.tableAidPackages)
        .select('*, aid_package_items(*, aid_items(*))')
        .eq('activity_id', dbId(activityId))
        .order('sort_order', ascending: true)
        .order('id', ascending: true);

    final list = <AidPackage>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = AidPackage.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  Future<AidPackage> createPackage(
      {required String activityId, required String name, String? notes}) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackages)
          .insert({
            'activity_id': dbId(activityId),
            'name': name.trim(),
            'notes':
                (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          })
          .select('*, aid_package_items(*, aid_items(*))')
          .single();
      return AidPackage.fromMap(res);
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<AidPackage> updatePackage(
      {required String id, required String name, String? notes}) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackages)
          .update({
            'name': name.trim(),
            'notes':
                (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
          })
          .eq('id', dbId(id))
          .select('*, aid_package_items(*, aid_items(*))')
          .single();
      return AidPackage.fromMap(res);
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<void> deletePackage(String id) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackages)
          .delete()
          .eq('id', dbId(id))
          .select('id');
      if ((res as List).isEmpty) {
        throw const DataException(
            'Tiada pakej dipadam (tiada kebenaran atau pakej tidak wujud).');
      }
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<AidPackageItem> addItem(String packageId, AidPackageItem item) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackageItems)
          .insert(item.toInsertMap(packageId))
          .select('*, aid_items(*)')
          .single();
      return AidPackageItem.fromMap(res);
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<AidPackageItem> updateItem(AidPackageItem item) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackageItems)
          .update(item.toUpdateMap())
          .eq('id', dbId(item.id))
          .select('*, aid_items(*)')
          .single();
      return AidPackageItem.fromMap(res);
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<void> deleteItem(String id) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidPackageItems)
          .delete()
          .eq('id', dbId(id))
          .select('id');
      if ((res as List).isEmpty) {
        throw const DataException(
            'Tiada item dipadam (tiada kebenaran atau item tidak wujud).');
      }
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  /// Salin pakej dari aktiviti lain; pulang bilangan pakej yang disalin.
  Future<int> copyFrom({required String from, required String to}) async {
    try {
      final res = await _client.rpc('copy_activity_packages',
          params: {'p_from': dbId(from), 'p_to': dbId(to)});
      return parseInt(res) ?? 0;
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<List<StockLine>> stockSummary(String activityId) async {
    try {
      final res = await _client.rpc('activity_stock_summary',
          params: {'p_activity_id': dbId(activityId)});
      return [
        for (final e in (res as List))
          if (e is Map<String, dynamic>) StockLine.fromMap(e),
      ];
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }

  Future<List<PackageCount>> packageCounts(String activityId) async {
    try {
      final res = await _client.rpc('activity_package_counts',
          params: {'p_activity_id': dbId(activityId)});
      return [
        for (final e in (res as List))
          if (e is Map<String, dynamic>) PackageCount.fromMap(e),
      ];
    } on PostgrestException catch (e) {
      throw _packageError(e);
    }
  }
}

/// Katalog item induk (aid_items).
class AidItemRepository {
  AidItemRepository(this._client);
  final SupabaseClient _client;

  /// Semua item (termasuk arkib), ikut nama.
  Future<List<AidItem>> all() async {
    final res = await _client
        .from(AppConstants.tableAidItems)
        .select('*')
        .order('name', ascending: true)
        .order('id', ascending: true);
    final list = <AidItem>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = AidItem.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  Future<AidItem> create({required String name, required String unit}) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidItems)
          .insert(AidItem(name: name, unit: unit).toInsertMap())
          .select('*')
          .single();
      return AidItem.fromMap(res);
    } on PostgrestException catch (e) {
      throw _itemError(e);
    }
  }

  Future<AidItem> _patch(String id, Map<String, dynamic> values) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidItems)
          .update(values)
          .eq('id', dbId(id))
          .select('*')
          .single();
      return AidItem.fromMap(res);
    } on PostgrestException catch (e) {
      throw _itemError(e);
    }
  }

  Future<AidItem> update(
          {required String id, required String name, required String unit}) =>
      _patch(id, {'name': name.trim(), 'unit': unit.trim()});

  Future<AidItem> archive(String id) =>
      _patch(id, {'archived_at': DateTime.now().toUtc().toIso8601String()});

  Future<AidItem> unarchive(String id) => _patch(id, {'archived_at': null});

  /// Padam item yang belum dipakai; item yang dipakai gagal (23503).
  Future<void> delete(String id) async {
    try {
      final res = await _client
          .from(AppConstants.tableAidItems)
          .delete()
          .eq('id', dbId(id))
          .select('id');
      if ((res as List).isEmpty) {
        throw const DataException(
            'Tiada item dipadam (tiada kebenaran atau item tidak wujud).');
      }
    } on PostgrestException catch (e) {
      throw _itemError(e);
    }
  }
}

final aidItemRepositoryProvider = Provider<AidItemRepository>((ref) {
  return AidItemRepository(ref.watch(supabaseClientProvider));
});

/// Semua item katalog termasuk yang diarkib (tapis `isArchived` di skrin).
final aidItemsProvider = FutureProvider<List<AidItem>>((ref) {
  return ref.watch(aidItemRepositoryProvider).all();
});

/// Operasi katalog oleh admin; membatalkan cache item, pakej dan ringkasan.
class AidItemActionController extends StateNotifier<AsyncValue<void>> {
  AidItemActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  Future<T?> _run<T>(Future<T> Function(AidItemRepository r) op) async {
    state = const AsyncLoading();
    try {
      final r = await op(_ref.read(aidItemRepositoryProvider));
      _ref.invalidate(aidItemsProvider);
      _ref.invalidate(packagesProvider);
      _ref.invalidate(stockSummaryProvider);
      state = const AsyncData(null);
      return r;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<AidItem?> create({required String name, required String unit}) =>
      _run((r) => r.create(name: name, unit: unit));

  Future<AidItem?> update(
          {required String id, required String name, required String unit}) =>
      _run((r) => r.update(id: id, name: name, unit: unit));

  Future<AidItem?> archive(String id) => _run((r) => r.archive(id));

  Future<AidItem?> unarchive(String id) => _run((r) => r.unarchive(id));

  Future<bool> delete(String id) async =>
      await _run<bool>((r) async {
        await r.delete(id);
        return true;
      }) ??
      false;
}

final aidItemActionControllerProvider =
    StateNotifierProvider<AidItemActionController, AsyncValue<void>>((ref) {
  return AidItemActionController(ref);
});

final packageRepositoryProvider = Provider<PackageRepository>((ref) {
  return PackageRepository(ref.watch(supabaseClientProvider));
});

/// Pakej bagi aktiviti (id aktiviti).
final packagesProvider =
    FutureProvider.family<List<AidPackage>, String>((ref, activityId) {
  return ref.watch(packageRepositoryProvider).forActivity(activityId);
});

final stockSummaryProvider =
    FutureProvider.family<List<StockLine>, String>((ref, activityId) {
  return ref.watch(packageRepositoryProvider).stockSummary(activityId);
});

final packageCountsProvider =
    FutureProvider.family<List<PackageCount>, String>((ref, activityId) {
  return ref.watch(packageRepositoryProvider).packageCounts(activityId);
});

/// Operasi pakej oleh admin; membatalkan cache pakej dan ringkasan.
class PackageActionController extends StateNotifier<AsyncValue<void>> {
  PackageActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  Future<T?> _run<T>(Future<T> Function(PackageRepository r) op) async {
    state = const AsyncLoading();
    try {
      final r = await op(_ref.read(packageRepositoryProvider));
      _ref.invalidate(packagesProvider);
      _ref.invalidate(stockSummaryProvider);
      _ref.invalidate(packageCountsProvider);
      state = const AsyncData(null);
      return r;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<AidPackage?> createPackage(
          {required String activityId, required String name, String? notes}) =>
      _run((r) =>
          r.createPackage(activityId: activityId, name: name, notes: notes));

  Future<AidPackage?> updatePackage(
          {required String id, required String name, String? notes}) =>
      _run((r) => r.updatePackage(id: id, name: name, notes: notes));

  Future<bool> deletePackage(String id) async =>
      await _run<bool>((r) async {
        await r.deletePackage(id);
        return true;
      }) ??
      false;

  Future<AidPackageItem?> addItem(String packageId, AidPackageItem item) =>
      _run((r) => r.addItem(packageId, item));

  Future<AidPackageItem?> updateItem(AidPackageItem item) =>
      _run((r) => r.updateItem(item));

  Future<bool> deleteItem(String id) async =>
      await _run<bool>((r) async {
        await r.deleteItem(id);
        return true;
      }) ??
      false;

  /// Pulang bilangan pakej disalin, atau null jika gagal.
  Future<int?> copyFrom({required String from, required String to}) =>
      _run((r) => r.copyFrom(from: from, to: to));
}

final packageActionControllerProvider =
    StateNotifierProvider<PackageActionController, AsyncValue<void>>((ref) {
  return PackageActionController(ref);
});
