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
          'item_name': 'minyak masak',
          'quantity': '1.00',
          'unit': 'liter',
          'sort_order': 1
        },
        {
          'id': 11,
          'package_id': id,
          'item_name': 'beras',
          'quantity': '10.00',
          'unit': 'kg',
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
      expect(s.url.queryParameters['select'], contains('aid_package_items'));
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
      await repo.addItem('3',
          const AidPackageItem(itemName: 'beras', quantity: 10, unit: 'kg'));
      final s = fake.sent.single;
      expect(s.url.path, '/rest/v1/aid_package_items');
      expect(s.json['package_id'], 3);
      expect(s.json['item_name'], 'beras');
      expect(s.json['quantity'], 10.0);
      expect(s.json['unit'], 'kg');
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
            {'item_name': 'beras', 'unit': 'kg', 'total_quantity': '30.00'},
            {'item_name': 'tin sardin', 'unit': 'tin', 'total_quantity': 6},
          ]));
      final stock = await repo.stockSummary('2');
      expect(fake.sent.single.url.path, '/rest/v1/rpc/activity_stock_summary');
      expect(fake.sent.single.json, {'p_activity_id': 2});
      expect(stock.first.total, 30.0);
      expect(stock.last.itemName, 'tin sardin');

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
                {'package_id': 3, 'quantity': 2, 'aid_packages': pkgRow()},
              ],
            }
          ]));
      final list = await repo.forRecipient('7');
      expect(fake.sent.single.url.queryParameters['select'],
          contains('aid_record_packages'));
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

  test('formatQty dan kAidTypes', () {
    expect(formatQty(10), '10');
    expect(formatQty(0.5), '0.5');
    expect(formatQty(1.25), '1.25');
    expect(kAidTypes.containsKey('pakej'), isTrue);
    expect(kPackageUnits,
        ['kg', 'g', 'liter', 'ml', 'paket', 'botol', 'tin', 'kotak', 'unit']);
  });
}
