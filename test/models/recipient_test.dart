import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/activity.dart';
import 'package:mohinfaq/models/aid_record.dart';
import 'package:mohinfaq/models/recipient.dart';

Map<String, dynamic> row({dynamic lat = 3.5, dynamic lng = 103.4}) => {
      'id': 7,
      'name': 'Ali',
      'phone_number': '0123456789',
      'address': 'Kuantan',
      'latitude': lat,
      'longitude': lng,
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': null,
    };

void main() {
  group('Recipient.fromMap', () {
    test('menerima lat/lng int, double dan String; id bigint jadi String', () {
      final a = Recipient.fromMap(row(lat: 3, lng: 103));
      expect([a.latitude, a.longitude], [3.0, 103.0]);
      expect(a.id, '7');
      final b = Recipient.fromMap(row(lat: 3.25, lng: 103.5));
      expect([b.latitude, b.longitude], [3.25, 103.5]);
      final c = Recipient.fromMap(row(lat: '3.25', lng: '103.5'));
      expect([c.latitude, c.longitude], [3.25, 103.5]);
      expect(c.createdAt, DateTime.utc(2026, 12, 1));
      expect(c.updatedAt, isNull);
    });

    test('tryFromMap null untuk data rosak, tidak melontar', () {
      expect(Recipient.tryFromMap(row(lat: null)), isNull);
      expect(Recipient.tryFromMap(row(lng: 'abc')), isNull);
      expect(Recipient.tryFromMap({...row(), 'id': null}), isNull);
      expect(Recipient.tryFromMap(row()), isNotNull);
    });
  });

  group('Recipient toInsertMap / toUpdateMap', () {
    test('kunci tepat, tiada remark', () {
      final i = Recipient.fromMap(row());
      expect(i.toInsertMap().keys.toSet(),
          {'name', 'phone_number', 'address', 'latitude', 'longitude'});
      final u = i.toUpdateMap();
      expect(u.keys.toSet(), {
        'name',
        'phone_number',
        'address',
        'latitude',
        'longitude',
        'updated_at'
      });
      expect(DateTime.parse(u['updated_at'] as String).isUtc, isTrue);
    });

    test('pusingan balik dan copyWith', () {
      final i = Recipient.fromMap(row());
      final j = Recipient.fromMap({...i.toInsertMap(), 'id': i.id});
      expect([j.name, j.phoneNumber, j.address, j.latitude, j.longitude],
          [i.name, i.phoneNumber, i.address, i.latitude, i.longitude]);
      expect(i.copyWith(name: 'Abu').address, 'Kuantan');
    });
  });

  group('Activity', () {
    test('fromMap, tarikh sahaja dan toInsertMap tanpa is_current', () {
      final a = Activity.fromMap({
        'id': 3,
        'name': ' Ramadan 2026 ',
        'starts_on': '2026-03-01',
        'ends_on': null,
        'notes': null,
        'is_current': true,
      });
      expect(a.id, '3');
      expect(a.isCurrent, isTrue);
      expect(a.startsOn, DateTime(2026, 3, 1));
      final m = a.toInsertMap();
      expect(m['name'], 'Ramadan 2026');
      expect(m['starts_on'], '2026-03-01');
      expect(m['ends_on'], isNull);
      expect(m.containsKey('is_current'), isFalse);
      expect(Activity.tryFromMap({'name': 'x'}), isNull);
    });

    test('copyWith: tidak diberi kekal, null kosongkan', () {
      final a =
          Activity(id: '1', name: 'A', notes: 'n', startsOn: DateTime(2026));
      expect(a.copyWith(name: 'B').notes, 'n');
      expect(a.copyWith(notes: null).notes, isNull);
      expect(a.copyWith(startsOn: null).startsOn, isNull);
    });
  });

  group('AidRecord', () {
    final map = {
      'id': 9,
      'activity_id': 2,
      'recipient_id': 7,
      'aid_type': 'tunai',
      'amount_rm': '150.50',
      'household_size': 5,
      'monthly_income_rm': 1200,
      'housing': 'sewa',
      'tags': ['oku', 'yatim'],
      'notes': null,
      'given_at': '2026-12-01T00:00:00Z',
    };

    test('fromMap menghurai numeric (String/int) dan tags', () {
      final r = AidRecord.fromMap(map);
      expect([r.id, r.activityId, r.recipientId], ['9', '2', '7']);
      expect(r.amountRm, 150.5);
      expect(r.monthlyIncomeRm, 1200.0);
      expect(r.householdSize, 5);
      expect(r.tags, ['oku', 'yatim']);
      expect(AidRecord.tryFromMap({...map, 'recipient_id': null}), isNull);
    });

    test('toInsertMap hantar id sebagai int; toUpdateMap tanpa id', () {
      final r = AidRecord.fromMap(map);
      final ins = r.toInsertMap();
      expect(ins['activity_id'], 2);
      expect(ins['recipient_id'], 7);
      expect(ins['tags'], ['oku', 'yatim']);
      expect(ins.containsKey('id'), isFalse);
      final upd = r.toUpdateMap();
      expect(upd.containsKey('activity_id'), isFalse);
      expect(upd.containsKey('recipient_id'), isFalse);
    });

    test('label BM sepadan dengan nilai yang dibenarkan DB', () {
      expect(kAidTypes.keys, ['tunai', 'barang', 'makanan', 'pakej', 'lain']);
      expect(kHousingTypes.keys, ['sendiri', 'sewa', 'kampung', 'lain']);
      expect(kAidTags.keys,
          ['oku', 'warga_emas', 'ibu_tunggal', 'yatim', 'pesakit']);
    });
  });
}
