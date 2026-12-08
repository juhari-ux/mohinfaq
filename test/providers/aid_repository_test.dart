import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/aid_record.dart';
import 'package:mohinfaq/providers/aid_providers.dart';
import 'package:mohinfaq/providers/auth_providers.dart';

import '../helpers/mock_supabase.dart';

Map<String, dynamic> aidRow({
  Object id = 1,
  Object activity = 2,
  Object recipient = 7,
}) =>
    {
      'id': id,
      'activity_id': activity,
      'recipient_id': recipient,
      'aid_type': 'tunai',
      'amount_rm': 100,
      'household_size': 4,
      'monthly_income_rm': 900.5,
      'housing': 'sewa',
      'tags': ['oku'],
      'notes': null,
      'given_at': '2026-12-01T00:00:00Z',
    };

const dupBody = {
  'code': '23505',
  'message': 'duplicate key value violates unique constraint',
  'details': null,
  'hint': null,
};

void main() {
  late FakeSupabase fake;
  late AidRepository repo;

  void useResponse(http.Response Function(Sent) r) {
    fake = FakeSupabase(r);
    repo = AidRepository(fake.client);
  }

  const record = AidRecord(
    activityId: '2',
    recipientId: '7',
    aidType: 'tunai',
    amountRm: 100,
    tags: ['oku'],
  );

  test('forRecipient: GET dengan recipient_id dan susun given_at desc',
      () async {
    useResponse((_) => jsonResp([aidRow(), aidRow(id: 2, activity: 3)]));
    final list = await repo.forRecipient('7');
    final s = fake.sent.single;
    expect(s.method, 'GET');
    expect(s.url.path, '/rest/v1/aid_records');
    expect(s.url.queryParameters['recipient_id'], 'eq.7');
    expect(s.url.queryParameters['order'], startsWith('given_at.desc'));
    expect(list.map((e) => e.id), ['1', '2']);
    expect(list.first.amountRm, 100.0);
  });

  test('recipientIdsForActivity -> Set<String>', () async {
    useResponse((_) => jsonResp([
          {'recipient_id': 7},
          {'recipient_id': 8},
          {'recipient_id': 7},
        ]));
    final ids = await repo.recipientIdsForActivity('2');
    final s = fake.sent.single;
    expect(s.url.queryParameters['activity_id'], 'eq.2');
    expect(s.url.queryParameters['select'], 'recipient_id');
    expect(ids, {'7', '8'});
  });

  test('countsByRecipient mengira rekod setiap penerima', () async {
    useResponse((_) => jsonResp([
          {'recipient_id': 7},
          {'recipient_id': 8},
          {'recipient_id': 7},
        ]));
    expect(await repo.countsByRecipient(), {'7': 2, '8': 1});
  });

  test('insert: POST, id sebagai int, hurai balasan', () async {
    useResponse((_) => jsonResp(aidRow(id: 55), 201));
    final r = await repo.insert(record);
    final s = fake.sent.single;
    expect(s.method, 'POST');
    expect(s.url.path, '/rest/v1/aid_records');
    expect(s.json['activity_id'], 2);
    expect(s.json['recipient_id'], 7);
    expect(s.json['tags'], ['oku']);
    expect(r.id, '55');
  });

  test('insert 23505 -> mesej BM sudah menerima bantuan', () async {
    useResponse((_) => jsonResp(dupBody, 409));
    await expectLater(
      repo.insert(record),
      throwsA(predicate((e) => e.toString() == kAidDuplicateMessage)),
    );
    expect(kAidDuplicateMessage,
        'Penerima ini sudah menerima bantuan dalam aktiviti ini.');
  });

  test('update: PATCH ikut id, tanpa activity_id/recipient_id', () async {
    useResponse((_) => jsonResp(aidRow(id: 5)));
    final r = await repo.update(record.copyWith(id: '5', amountRm: 120.0));
    final s = fake.sent.single;
    expect(s.method, 'PATCH');
    expect(s.url.queryParameters['id'], 'eq.5');
    expect(s.json['amount_rm'], 120.0);
    expect(s.json.containsKey('activity_id'), isFalse);
    expect(r.id, '5');
  });

  test('delete: berjaya bila 1 baris; gagal bila 0 baris', () async {
    useResponse((_) => jsonResp([
          {'id': 5}
        ]));
    await repo.delete('5');
    expect(fake.sent.single.method, 'DELETE');
    expect(fake.sent.single.url.queryParameters['id'], 'eq.5');

    useResponse((_) => jsonResp([]));
    await expectLater(repo.delete('5'), throwsA(isA<Exception>()));
  });

  group('aidCountsProvider', () {
    test('kosong dan tiada panggilan rangkaian jika bukan editor/admin',
        () async {
      useResponse((_) => jsonResp([
            {'recipient_id': 7}
          ]));
      final c = ProviderContainer(overrides: [
        aidRepositoryProvider.overrideWithValue(repo),
        userProfileProvider
            .overrideWith((_) async => const UserProfile(role: 'pending')),
      ]);
      addTearDown(c.dispose);
      expect(await c.read(aidCountsProvider.future), isEmpty);
      expect(fake.sent, isEmpty);
    });

    test('editor mendapat kiraan', () async {
      useResponse((_) => jsonResp([
            {'recipient_id': 7},
            {'recipient_id': 7}
          ]));
      final c = ProviderContainer(overrides: [
        aidRepositoryProvider.overrideWithValue(repo),
        userProfileProvider
            .overrideWith((_) async => const UserProfile(role: 'editor')),
      ]);
      addTearDown(c.dispose);
      expect(await c.read(aidCountsProvider.future), {'7': 2});
    });
  });

  test('AidActionController: 23505 -> null dan AsyncError bermesej BM',
      () async {
    useResponse((_) => jsonResp(dupBody, 409));
    final c = ProviderContainer(
        overrides: [aidRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(c.dispose);
    final r = await c.read(aidActionControllerProvider.notifier).insert(record);
    expect(r, isNull);
    final st = c.read(aidActionControllerProvider);
    expect(st.hasError, isTrue);
    expect(st.error.toString(), kAidDuplicateMessage);
  });
}
