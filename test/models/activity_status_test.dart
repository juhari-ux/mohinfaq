import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/activity.dart';
import 'package:mohinfaq/providers/activity_providers.dart';

Activity act({DateTime? s, DateTime? e}) =>
    Activity(id: '1', name: 'A', startsOn: s, endsOn: e);

void main() {
  final d10 = DateTime(2026, 12, 10);
  final d12 = DateTime(2026, 12, 12);

  group('Activity.statusOn', () {
    final a = act(s: d10, e: d12);
    test('sempadan hari', () {
      expect(a.statusOn(DateTime(2026, 12, 9)), ActivityStatus.notStarted);
      expect(a.statusOn(d10), ActivityStatus.open);
      expect(a.statusOn(DateTime(2026, 12, 11)), ActivityStatus.open);
      expect(a.statusOn(d12), ActivityStatus.open); // ends_on inklusif
      expect(a.statusOn(DateTime(2026, 12, 13)), ActivityStatus.ended);
    });
    test('masa dalam hari diabaikan', () {
      expect(
          a.statusOn(DateTime(2026, 12, 12, 23, 59, 59)), ActivityStatus.open);
      expect(a.statusOn(DateTime(2026, 12, 10, 0, 0, 1)), ActivityStatus.open);
    });
    test('kosong: tiada had mula / terbuka', () {
      expect(act().statusOn(d10), ActivityStatus.open);
      expect(act(e: d12).statusOn(DateTime(2000, 1, 1)), ActivityStatus.open);
      expect(
          act(e: d12).statusOn(DateTime(2026, 12, 13)), ActivityStatus.ended);
      expect(act(s: d10).statusOn(DateTime(2099, 1, 1)), ActivityStatus.open);
      expect(act(s: d10).statusOn(DateTime(2026, 12, 9)),
          ActivityStatus.notStarted);
    });
    test('hari tunggal (mula = tamat)', () {
      final one = act(s: d10, e: d10);
      expect(one.statusOn(d10), ActivityStatus.open);
      expect(one.statusOn(DateTime(2026, 12, 11)), ActivityStatus.ended);
    });
    test('sempadan tahun dan bulan', () {
      final a = act(s: DateTime(2026, 12, 31), e: DateTime(2027, 1, 1));
      expect(a.statusOn(DateTime(2026, 12, 30)), ActivityStatus.notStarted);
      expect(a.statusOn(DateTime(2027, 1, 1)), ActivityStatus.open);
      expect(a.statusOn(DateTime(2027, 1, 2)), ActivityStatus.ended);
    });
  });

  group('malaysiaToday', () {
    test('UTC 16:00 ke atas sudah hari berikutnya di Malaysia', () {
      expect(malaysiaToday(DateTime.utc(2026, 12, 9, 15, 59, 59)),
          DateTime(2026, 12, 9));
      expect(malaysiaToday(DateTime.utc(2026, 12, 9, 16, 0, 0)),
          DateTime(2026, 12, 10));
      expect(malaysiaToday(DateTime.utc(2026, 12, 31, 16, 0)),
          DateTime(2027, 1, 1));
    });
    test('input tempatan ditukar ke UTC dahulu', () {
      // 00:30 pada 10 Dis waktu Malaysia = 16:30 UTC 9 Dis
      final my = DateTime.utc(2026, 12, 9, 16, 30);
      expect(malaysiaToday(my), DateTime(2026, 12, 10));
    });
  });

  group('currentActivityStatusProvider', () {
    Future<ActivityStatus> run(List<Activity> list) {
      final c = ProviderContainer(overrides: [
        activityListProvider.overrideWith((_) async => list),
      ]);
      addTearDown(c.dispose);
      return c.read(currentActivityStatusProvider.future);
    }

    test('tiada aktiviti semasa -> none', () async {
      expect(await run([act()]), ActivityStatus.none);
      expect(await run([]), ActivityStatus.none);
    });
    test('aktiviti semasa terbuka / tamat', () async {
      expect(await run([act().copyWith(isCurrent: true)]), ActivityStatus.open);
      final past = DateTime(2000, 1, 1);
      expect(await run([act(s: past, e: past).copyWith(isCurrent: true)]),
          ActivityStatus.ended);
    });
  });
}
