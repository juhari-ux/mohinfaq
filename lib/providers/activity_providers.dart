import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_constants.dart';
import '../core/data_exception.dart';
import '../models/activity.dart';
import '../models/db_id.dart';
import 'recipient_providers.dart' show supabaseClientProvider;

DataException _activityError(PostgrestException e) {
  switch (e.code) {
    case '23505':
      return const DataException('Nama aktiviti ini sudah wujud.');
    case '42501':
      return const DataException('Hanya admin boleh mengurus aktiviti.');
    case 'P0002':
      return const DataException('Aktiviti tidak wujud.');
    default:
      return const DataException('Operasi aktiviti gagal. Sila cuba lagi.');
  }
}

class ActivityRepository {
  ActivityRepository(this._client);
  final SupabaseClient _client;

  /// Aktiviti semasa dahulu, kemudian yang terbaharu.
  Future<List<Activity>> fetchAll() async {
    final res = await _client
        .from(AppConstants.tableActivities)
        .select('*')
        .order('is_current', ascending: false)
        .order('created_at', ascending: false);

    final list = <Activity>[];
    for (final e in (res as List)) {
      if (e is! Map<String, dynamic>) continue;
      final item = Activity.tryFromMap(e);
      if (item != null) list.add(item);
    }
    return list;
  }

  Future<Activity> create(Activity activity) async {
    try {
      final res = await _client
          .from(AppConstants.tableActivities)
          .insert(activity.toInsertMap())
          .select('*')
          .single();
      return Activity.fromMap(res);
    } on PostgrestException catch (e) {
      throw _activityError(e);
    }
  }

  Future<Activity> update(Activity activity) async {
    try {
      final res = await _client
          .from(AppConstants.tableActivities)
          .update(activity.toUpdateMap())
          .eq('id', dbId(activity.id))
          .select('*')
          .single();
      return Activity.fromMap(res);
    } on PostgrestException catch (e) {
      throw _activityError(e);
    }
  }

  /// Tukar aktiviti semasa melalui RPC `set_current_activity`.
  Future<void> setCurrent(String id) async {
    try {
      await _client.rpc('set_current_activity', params: {'p_id': dbId(id)});
    } on PostgrestException catch (e) {
      throw _activityError(e);
    }
  }
}

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(ref.watch(supabaseClientProvider));
});

final activityListProvider = FutureProvider<List<Activity>>((ref) async {
  return ref.watch(activityRepositoryProvider).fetchAll();
});

/// Aktiviti semasa, atau null kalau tiada.
final currentActivityProvider = FutureProvider<Activity?>((ref) async {
  final list = await ref.watch(activityListProvider.future);
  for (final a in list) {
    if (a.isCurrent) return a;
  }
  return null;
});

class ActivityActionController extends StateNotifier<AsyncValue<void>> {
  ActivityActionController(this._ref) : super(const AsyncData(null));
  final Ref _ref;

  Future<T?> _run<T>(Future<T> Function(ActivityRepository repo) op) async {
    state = const AsyncLoading();
    try {
      final r = await op(_ref.read(activityRepositoryProvider));
      _ref.invalidate(activityListProvider);
      state = const AsyncData(null);
      return r;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  Future<Activity?> create(Activity activity) =>
      _run((r) => r.create(activity));

  Future<Activity?> update(Activity activity) =>
      _run((r) => r.update(activity));

  Future<bool> setCurrent(String id) async {
    final ok = await _run<bool>((r) async {
      await r.setCurrent(id);
      return true;
    });
    return ok ?? false;
  }
}

final activityActionControllerProvider =
    StateNotifierProvider<ActivityActionController, AsyncValue<void>>((ref) {
  return ActivityActionController(ref);
});

/// Status aktiviti semasa untuk butang sumbangan (`none` jika tiada aktiviti
/// semasa). Menunggu data dimuat; ralat dilontar semula.
final currentActivityStatusProvider =
    FutureProvider<ActivityStatus>((ref) async {
  final a = await ref.watch(currentActivityProvider.future);
  return a == null ? ActivityStatus.none : a.statusOn();
});
