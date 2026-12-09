import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/aid_package.dart';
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

  group('save (RPC save_aid_record)', () {
    const pkgs = [
      AidRecordPackage(packageId: '3', quantity: 2),
      AidRecordPackage(packageId: '4', quantity: 1),
    ];
    const items = [AidRecordItem(itemId: '9', quantity: 2.5)];

    test('baru: satu panggilan RPC, p_record_id null, id int, pulang id',
        () async {
      useResponse((_) => jsonResp(55));
      final r = await repo.save(record.copyWith(packages: pkgs, items: items));
      final s = fake.sent.single;
      expect(s.method, 'POST');
      expect(s.url.path, '/rest/v1/rpc/save_aid_record');
      expect(s.json['p_record_id'], isNull);
      expect(s.json['p_record']['activity_id'], 2);
      expect(s.json['p_record']['recipient_id'], 7);
      expect(s.json['p_record']['tags'], ['oku']);
      expect(s.json['p_packages'], [
        {'package_id': 3, 'quantity': 2},
        {'package_id': 4, 'quantity': 1},
      ]);
      expect(s.json['p_items'], [
        {'item_id': 9, 'quantity': 2.5}
      ]);
      expect(r.id, '55');
      expect(r.items.single.itemId, '9');
    });

    test('ubah: p_record_id ada, tanpa activity_id/recipient_id', () async {
      useResponse((_) => jsonResp(5));
      final r = await repo.save(record.copyWith(id: '5', amountRm: 120.0));
      final s = fake.sent.single;
      expect(s.json['p_record_id'], 5);
      expect(s.json['p_record']['amount_rm'], 120.0);
      expect(s.json['p_record'].containsKey('activity_id'), isFalse);
      expect(s.json['p_packages'], isEmpty);
      expect(s.json['p_items'], isEmpty);
      expect(r.id, '5');
    });

    test('23505 -> mesej BM sudah menerima bantuan', () async {
      useResponse((_) => jsonResp(dupBody, 409));
      await expectLater(
        repo.save(record),
        throwsA(predicate((e) => e.toString() == kAidDuplicateMessage)),
      );
      expect(kAidDuplicateMessage,
          'Penerima ini sudah menerima bantuan dalam aktiviti ini.');
    });

    test('23514 tarikh -> mesej aktiviti tidak berjalan', () async {
      useResponse((_) => jsonResp({
            'code': '23514',
            'message': 'Aktiviti ini tidak sedang berjalan.',
            'details': null,
            'hint': null,
          }, 400));
      await expectLater(
        repo.save(record),
        throwsA(predicate((e) => e.toString() == kAidActivityClosedMessage)),
      );
    });

    test('23514 lain (item arkib) bukan mesej tarikh; 23503 dan 42501',
        () async {
      Map<String, dynamic> err(String c, String m) =>
          {'code': c, 'message': m, 'details': null, 'hint': null};
      useResponse((_) => jsonResp(err('23514', 'Item sudah diarkib'), 400));
      await expectLater(
          repo.save(record),
          throwsA(predicate((e) =>
              e.toString() != kAidActivityClosedMessage &&
              e.toString().contains('tidak sah'))));
      useResponse((_) => jsonResp(err('23503', 'x'), 409));
      await expectLater(repo.save(record),
          throwsA(predicate((e) => e.toString().contains('tidak lagi wujud'))));
      useResponse((_) => jsonResp(err('42501', 'Tiada kebenaran.'), 403));
      await expectLater(repo.save(record),
          throwsA(predicate((e) => e.toString().contains('tiada kebenaran'))));
    });
  });

  test('AidRecord.fromMap memuatkan item terus; describe() sertakan item', () {
    final r = AidRecord.fromMap({
      ...aidRow(),
      'aid_record_packages': [
        {
          'package_id': 3,
          'quantity': 2,
          'aid_packages': {'id': 3, 'activity_id': 2, 'name': 'Pakej A'},
          'aid_record_package_items': [
            {'item_id': 1, 'item_name': 'beras', 'unit': 'kg', 'quantity': 10}
          ],
        }
      ],
      'aid_record_items': [
        {'item_id': 9, 'item_name': 'gula', 'unit': 'kg', 'quantity': '2.50'},
        {'item_id': 8, 'item_name': 'biskut', 'unit': 'paket', 'quantity': 3},
      ],
    });
    expect(r.items.map((i) => i.itemName), ['biskut', 'gula']);
    expect(r.items.last.quantity, 2.5);
    expect(
        r.describe(), 'Pakej A x2: beras 10 kg; biskut 3 paket; gula 2.5 kg');
    expect(kAidRecordSelect, contains('aid_record_items(item_id'));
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
    final r = await c.read(aidActionControllerProvider.notifier).save(record);
    expect(r, isNull);
    final st = c.read(aidActionControllerProvider);
    expect(st.hasError, isTrue);
    expect(st.error.toString(), kAidDuplicateMessage);
  });
}
