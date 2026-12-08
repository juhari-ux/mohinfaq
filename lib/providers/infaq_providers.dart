import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/location_service.dart';
import '../models/infaq.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class InfaqRepository {
  InfaqRepository(this._client);
  final SupabaseClient _client;

  Future<List<Infaq>> fetchAll() async {
    final res = await _client
        .from(AppConstants.tableInfaqLocations)
        .select('*')
        .order('created_at', ascending: false);

    final list = <Infaq>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = Infaq.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  Future<Infaq> insert({
    required String name,
    required String phoneNumber,
    required String address,
    String? remark,
    required double latitude,
    required double longitude,
  }) async {
    final payload = Infaq(
      id: '',
      name: name,
      phoneNumber: phoneNumber,
      address: address,
      remark: remark,
      latitude: latitude,
      longitude: longitude,
    ).toInsertMap();

    final res = await _client
        .from(AppConstants.tableInfaqLocations)
        .insert(payload)
        .select('*')
        .single();

    return Infaq.fromMap(res);
  }

  Future<Infaq> update(Infaq infaq) async {
    final res = await _client
        .from(AppConstants.tableInfaqLocations)
        .update(infaq.toUpdateMap())
        .eq('id', infaq.id)
        .select('*')
        .single();

    return Infaq.fromMap(res);
  }

  Future<void> delete(String id) async {
    final res = await _client
        .from(AppConstants.tableInfaqLocations)
        .delete()
        .eq('id', id)
        .select('id');

    if ((res as List).isEmpty) {
      throw StateError(
        'Tiada rekod dipadam (tiada kebenaran atau id tidak wujud).',
      );
    }
  }
}

final infaqRepositoryProvider = Provider<InfaqRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return InfaqRepository(client);
});

final infaqListProvider = FutureProvider<List<Infaq>>((ref) async {
  final repo = ref.watch(infaqRepositoryProvider);
  return repo.fetchAll();
});

class InfaqActionController extends StateNotifier<AsyncValue<void>> {
  InfaqActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  Future<Infaq?> add({
    required String name,
    required String phoneNumber,
    required String address,
    String? remark,
    required double latitude,
    required double longitude,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(infaqRepositoryProvider);
      final created = await repo.insert(
        name: name,
        phoneNumber: phoneNumber,
        address: address,
        remark: remark,
        latitude: latitude,
        longitude: longitude,
      );
      _ref.invalidate(infaqListProvider);
      state = const AsyncData(null);
      return created;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<Infaq?> update(Infaq infaq) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(infaqRepositoryProvider);
      final updated = await repo.update(infaq);
      _ref.invalidate(infaqListProvider);
      state = const AsyncData(null);
      return updated;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<bool> delete(String id) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(infaqRepositoryProvider);
      await repo.delete(id);
      _ref.invalidate(infaqListProvider);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final infaqActionControllerProvider =
    StateNotifierProvider<InfaqActionController, AsyncValue<void>>((ref) {
  return InfaqActionController(ref);
});
