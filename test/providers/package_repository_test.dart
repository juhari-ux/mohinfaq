import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mohinfaq/models/aid_package.dart';
import 'package:mohinfaq/models/aid_record.dart';
import 'package:mohinfaq/providers/aid_providers.dart';
import 'package:mohinfaq/providers/package_providers.dart';

import '../helpers/mock_supabase.dart';

Map<String, dynamic> pkgRow({Object id = 3, String name = 'Pakej A'}) => {
      'id': id,
      'activity_id': 2,
      'name': name,
      'notes': null,
      'sort_order': 0,
      'aid_package_items': [
        {
          'id': 12,
          'package_id': id,
          'item_id': 22,
          'aid_items': {
            'id': 22,
            'name': 'minyak masak',
            'unit': 'liter',
            'archived_at': null
          },
          'quantity': '1.00',
          'sort_order': 1
        },
        {
          'id': 11,
          'package_id': id,
          'item_id': 21,
          'aid_items': {
            'id': 21,
            'name': 'beras',
            'unit': 'kg',
            'archived_at': null
          },
          'quantity': '10.00',
          'sort_order': 0
        },
      ],
    };

Map<String, dynamic> aidRow(Object id) => {
      'id': id,
      'activity_id': 2,
      'recipient_id': 7,
      'aid_type': 'pakej',
      'tags': <String>[],
      'given_at': '2026-12-01T00:00:00Z',
    };

const rpcErr = {
  'code': '42501',
  'message': 'Tiada kebenaran.',
  'details': null,
  'hint': null,
};

void main() {
  late FakeSupabase fake;

  PackageRepository pkgRepo(http.Response Function(Sent) r) {
    fake = FakeSupabase(r);
    return PackageRepository(fake.client);
  }

  AidRepository aidRepo(http.Response Function(Sent) r) {
    fake = FakeSupabase(r);
    return AidRepository(fake.client);
  }

  group('PackageRepository', () {
    test('forActivity: select dengan item, ikut aktiviti, item tersusun',
        () async {
      final repo = pkgRepo((_) => jsonResp([pkgRow()]));
      final list = await repo.forActivity('2');
      final s = fake.sent.single;
      expect(s.method, 'GET');
      expect(s.url.path, '/rest/v1/aid_packages');
      expect(s.url.queryParameters['select'],
          contains('aid_package_items(*,aid_items(*))'));
      expect(s.url.queryParameters['activity_id'], 'eq.2');
      expect(list.single.name, 'Pakej A');
      expect(
          list.single.items.map((i) => i.itemName), ['beras', 'minyak masak']);
      expect(list.single.itemsSummary, 'beras 10 kg, minyak masak 1 liter');
    });

    test('createPackage: POST payload; 23505 -> mesej BM', () async {
      var repo = pkgRepo((_) => jsonResp(pkgRow(), 201));
      await repo.createPackage(activityId: '2', name: ' Pakej A ');
      var s = fake.sent.single;
      expect(s.method, 'POST');
      expect(s.json['activity_id'], 2);
      expect(s.json['name'], 'Pakej A');

      repo = pkgRepo((_) => jsonResp(
          {'code': '23505', 'message': 'dup', 'details': null, 'hint': null},
          409));
      await expectLater(
        repo.createPackage(activityId: '2', name: 'Pakej A'),
        throwsA(predicate((e) => e.toString().contains('sudah wujud'))),
      );
    });

    test('deletePackage 23503 -> mesej sudah digunakan', () async {
      final repo = pkgRepo((_) => jsonResp(
          {'code': '23503', 'message': 'fk', 'details': null, 'hint': null},
          409));
      await expectLater(
        repo.deletePackage('3'),
        throwsA(predicate((e) => e.toString().contains('sudah digunakan'))),
      );
    });

    test('addItem: POST payload item', () async {
      final repo =
          pkgRepo((_) => jsonResp(pkgRow()['aid_package_items'][0], 201));
      await repo.addItem('3', const AidPackageItem(itemId: '21', quantity: 10));
      final s = fake.sent.single;
      expect(s.url.path, '/rest/v1/aid_package_items');
      expect(s.json['package_id'], 3);
      expect(s.json['item_id'], 21);
      expect(s.json['quantity'], 10.0);
      expect(s.json.containsKey('item_name'), isFalse);
      expect(s.json.containsKey('unit'), isFalse);
    });

    test('copyFrom: rpc copy_activity_packages dengan p_from/p_to', () async {
      final repo = pkgRepo((_) => jsonResp(2));
      final n = await repo.copyFrom(from: '1', to: '2');
      final s = fake.sent.single;
      expect(s.method, 'POST');
      expect(s.url.path, '/rest/v1/rpc/copy_activity_packages');
      expect(s.json, {'p_from': 1, 'p_to': 2});
      expect(n, 2);
    });

    test('stockSummary dan packageCounts: rpc dan hurai', () async {
      var repo = pkgRepo((_) => jsonResp([
            {
              'item_id': 21,
              'item_name': 'beras',
              'unit': 'kg',
              'total_quantity': '30.00'
            },
            {
              'item_id': 25,
              'item_name': 'tin sardin',
              'unit': 'tin',
              'total_quantity': 6
            },
          ]));
      final stock = await repo.stockSummary('2');
      expect(fake.sent.single.url.path, '/rest/v1/rpc/activity_stock_summary');
      expect(fake.sent.single.json, {'p_activity_id': 2});
      expect(stock.first.total, 30.0);
      expect(stock.last.itemName, 'tin sardin');
      expect(stock.last.itemId, '25');

      repo = pkgRepo((_) => jsonResp([
            {'package_id': 3, 'name': 'Pakej A', 'total': 5},
            {'package_id': 4, 'name': 'Pakej B', 'total': 0},
          ]));
      final counts = await repo.packageCounts('2');
      expect(fake.sent.single.url.path, '/rest/v1/rpc/activity_package_counts');
      expect(counts.map((c) => c.total), [5, 0]);
      expect(counts.first.packageId, '3');
    });
  });

  group('AidItemRepository', () {
    AidItemRepository itemRepo(http.Response Function(Sent) r) {
      fake = FakeSupabase(r);
      return AidItemRepository(fake.client);
    }

    const itemRow = {
      'id': 21,
      'name': 'beras',
      'unit': 'kg',
      'archived_at': null
    };
    Map<String, dynamic> err(String code, [String msg = 'x']) =>
        {'code': code, 'message': msg, 'details': null, 'hint': null};

    test('all: senarai termasuk arkib, tiada tapis archived_at', () async {
      final repo = itemRepo((_) => jsonResp([
            itemRow,
            {
              ...itemRow,
              'id': 22,
              'name': 'gula',
              'archived_at': '2026-12-08T00:00:00Z'
            },
          ]));
      final list = await repo.all();
      final s = fake.sent.single;
      expect(s.url.path, '/rest/v1/aid_items');
      expect(s.url.queryParameters.containsKey('archived_at'), isFalse);
      expect(list.map((i) => i.isArchived), [false, true]);
    });

    test('create dan update: payload', () async {
      var repo = itemRepo((_) => jsonResp(itemRow, 201));
      await repo.create(name: ' beras ', unit: 'kg');
      expect(fake.sent.single.method, 'POST');
      expect(fake.sent.single.json, {'name': 'beras', 'unit': 'kg'});

      repo = itemRepo((_) => jsonResp(itemRow));
      await repo.update(id: '21', name: 'beras wangi', unit: 'kg');
      expect(fake.sent.single.method, 'PATCH');
      expect(fake.sent.single.url.queryParameters['id'], 'eq.21');
      expect(fake.sent.single.json, {'name': 'beras wangi', 'unit': 'kg'});
    });

    test('archive hantar archived_at; unarchive hantar null', () async {
      var repo = itemRepo((_) => jsonResp(itemRow));
      await repo.archive('21');
      expect(fake.sent.single.json['archived_at'], isA<String>());
      repo = itemRepo((_) => jsonResp(itemRow));
      await repo.unarchive('21');
      expect(fake.sent.single.json, {'archived_at': null});
    });

    test('delete item dipakai (23503) -> mesej arkibkan sahaja', () async {
      final repo = itemRepo((_) => jsonResp(err('23503'), 409));
      await expectLater(
        repo.delete('21'),
        throwsA(predicate((e) => e
            .toString()
            .contains('Item ini sedang dipakai; arkibkan sahaja.'))),
      );
    });

    test('nama sama (23505) dan unit dikunci (23514)', () async {
      var repo = itemRepo((_) => jsonResp(err('23505'), 409));
      await expectLater(repo.create(name: 'beras', unit: 'kg'),
          throwsA(predicate((e) => e.toString().contains('sudah wujud'))));
      repo = itemRepo((_) => jsonResp(
          err('23514', 'Unit item yang sudah dipakai tidak boleh ditukar.'),
          400));
      await expectLater(
          repo.update(id: '21', name: 'beras', unit: 'g'),
          throwsA(
              predicate((e) => e.toString().contains('tidak boleh ditukar'))));
    });

    test('tambah item arkib ke pakej (23514) -> mesej arkib', () async {
      final repo = pkgRepo((_) => jsonResp(
          err('23514',
              'Item ini sudah diarkib dan tidak boleh ditambah ke pakej.'),
          400));
      await expectLater(
          repo.addItem('3', const AidPackageItem(itemId: '21', quantity: 1)),
          throwsA(predicate((e) => e.toString().contains('diarkib'))));
    });
  });

  group('AidRepository sumbangan terkini', () {
    test('recentForActivity: had 20, terbaru dulu, nama penerima', () async {
      final repo = aidRepo((_) => jsonResp([
            {
              ...aidRow(9),
              'recipients': {'name': 'Ali'}
            },
            {...aidRow(8), 'recipients': null},
          ]));
      final list = await repo.recentForActivity('2');
      final q = fake.sent.single.url.queryParameters;
      expect(fake.sent.single.url.path, '/rest/v1/aid_records');
      expect(q['select'], contains('recipients(name)'));
      expect(q['activity_id'], 'eq.2');
      expect(q['limit'], '20');
      expect(q['order'], 'given_at.desc.nullslast,id.desc.nullslast');
      expect(list.map((c) => c.recipientName), ['Ali', '']);
    });
  });

  group('AidRepository + pakej', () {
    const rec = AidRecord(
      activityId: '2',
      recipientId: '7',
      aidType: 'pakej',
      packages: [
        AidRecordPackage(packageId: '3', quantity: 2),
        AidRecordPackage(packageId: '4', quantity: 1),
      ],
    );

    test('forRecipient: select termasuk pakej dan describe()', () async {
      final repo = aidRepo((_) => jsonResp([
            {
              ...aidRow(9),
              'aid_record_packages': [
                {
                  'package_id': 3,
                  'quantity': 2,
                  // Pakej semasa sudah berubah; sejarah mesti ikut snapshot.
                  'aid_packages': {
                    'id': 3,
                    'activity_id': 2,
                    'name': 'Pakej A'
                  },
                  'aid_record_package_items': [
                    {
                      'item_id': 22,
                      'item_name': 'minyak masak',
                      'unit': 'liter',
                      'quantity': '1.00'
                    },
                    {
                      'item_id': 21,
                      'item_name': 'beras',
                      'unit': 'kg',
                      'quantity': '10.00'
                    },
                  ],
                },
              ],
            }
          ]));
      final list = await repo.forRecipient('7');
      final sel = fake.sent.single.url.queryParameters['select']!;
      expect(sel, contains('aid_record_package_items'));
      expect(sel, isNot(contains('aid_package_items')));
      expect(list.single.packages.single.describe(),
          'Pakej A x2: beras 10 kg, minyak masak 1 liter');
    });

    test('insert pakej: POST rekod kemudian rpc set_aid_packages', () async {
      final repo = aidRepo((s) => s.url.path.contains('/rpc/')
          ? jsonResp(null, 204)
          : jsonResp(aidRow(55), 201));
      final r = await repo.insert(rec);
      expect(fake.sent.length, 2);
      expect(fake.sent[0].url.path, '/rest/v1/aid_records');
      final rpc = fake.sent[1];
      expect(rpc.url.path, '/rest/v1/rpc/set_aid_packages');
      expect(rpc.json, {
        'p_aid_record_id': 55,
        'p_packages': [
          {'package_id': 3, 'quantity': 2},
          {'package_id': 4, 'quantity': 1},
        ],
      });
      expect(r.packages.length, 2);
    });

    test('insert pakej: rpc gagal -> rekod dibuang dan ralat dilontar',
        () async {
      final repo = aidRepo((s) {
        if (s.url.path.contains('/rpc/')) return jsonResp(rpcErr, 403);
        if (s.method == 'DELETE') return jsonResp([]);
        return jsonResp(aidRow(55), 201);
      });
      await expectLater(repo.insert(rec), throwsA(isA<Exception>()));
      final del = fake.sent.last;
      expect(del.method, 'DELETE');
      expect(del.url.queryParameters['id'], 'eq.55');
    });

    test('insert bukan pakej: tiada panggilan rpc', () async {
      final repo = aidRepo((_) => jsonResp(aidRow(56), 201));
      await repo.insert(
          const AidRecord(activityId: '2', recipientId: '7', aidType: 'tunai'));
      expect(fake.sent.single.url.path, '/rest/v1/aid_records');
    });

    test('update: tukar daripada pakej -> rpc dengan senarai kosong', () async {
      final repo = aidRepo((s) => s.url.path.contains('/rpc/')
          ? jsonResp(null, 204)
          : jsonResp(aidRow(5)));
      await repo.update(
        const AidRecord(
            id: '5', activityId: '2', recipientId: '7', aidType: 'tunai'),
        replacePackages: true,
      );
      expect(fake.sent.last.url.path, '/rest/v1/rpc/set_aid_packages');
      expect(fake.sent.last.json, {'p_aid_record_id': 5, 'p_packages': []});
    });
  });

  test('formatQty, kAidTypes dan AidItem', () {
    expect(const AidItem(id: '1', name: 'a', unit: 'kg').isArchived, isFalse);
    expect(
        AidItem.fromMap({
          'id': 1,
          'name': 'a',
          'unit': 'kg',
          'archived_at': '2026-12-08T00:00:00Z'
        }).isArchived,
        isTrue);
    expect(formatQty(10), '10');
    expect(formatQty(0.5), '0.5');
    expect(formatQty(1.25), '1.25');
    expect(kAidTypes.containsKey('pakej'), isTrue);
    expect(kPackageUnits,
        ['kg', 'g', 'liter', 'ml', 'paket', 'botol', 'tin', 'kotak', 'unit']);
  });
}
