import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/location_service.dart';
import '../models/recipient.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class RecipientRepository {
  RecipientRepository(this._client);
  final SupabaseClient _client;

  Future<List<Recipient>> fetchAll() async {
    final res = await _client
        .from(AppConstants.tableRecipients)
        .select('*')
        .order('created_at', ascending: false);

    final list = <Recipient>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = Recipient.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  Future<Recipient> insert({
    required String name,
    required String phoneNumber,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    final payload = Recipient(
      id: '',
      name: name,
      phoneNumber: phoneNumber,
      address: address,
      latitude: latitude,
      longitude: longitude,
    ).toInsertMap();

    final res = await _client
        .from(AppConstants.tableRecipients)
        .insert(payload)
        .select('*')
        .single();

    return Recipient.fromMap(res);
  }

  Future<Recipient> update(Recipient recipient) async {
    final res = await _client
        .from(AppConstants.tableRecipients)
        .update(recipient.toUpdateMap())
        .eq('id', recipient.id)
        .select('*')
        .single();

    return Recipient.fromMap(res);
  }

  Future<void> delete(String id) async {
    final res = await _client
        .from(AppConstants.tableRecipients)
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

final recipientRepositoryProvider = Provider<RecipientRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return RecipientRepository(client);
});

final recipientListProvider = FutureProvider<List<Recipient>>((ref) async {
  final repo = ref.watch(recipientRepositoryProvider);
  return repo.fetchAll();
});

class RecipientActionController extends StateNotifier<AsyncValue<void>> {
  RecipientActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  Future<Recipient?> add({
    required String name,
    required String phoneNumber,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(recipientRepositoryProvider);
      final created = await repo.insert(
        name: name,
        phoneNumber: phoneNumber,
        address: address,
        latitude: latitude,
        longitude: longitude,
      );
      _ref.invalidate(recipientListProvider);
      state = const AsyncData(null);
      return created;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<Recipient?> update(Recipient recipient) async {
    state = const AsyncLoading();
    try {
      final repo = _ref.read(recipientRepositoryProvider);
      final updated = await repo.update(recipient);
      _ref.invalidate(recipientListProvider);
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
      final repo = _ref.read(recipientRepositoryProvider);
      await repo.delete(id);
      _ref.invalidate(recipientListProvider);
      state = const AsyncData(null);
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      return false;
    }
  }
}

final recipientActionControllerProvider =
    StateNotifierProvider<RecipientActionController, AsyncValue<void>>((ref) {
  return RecipientActionController(ref);
});
