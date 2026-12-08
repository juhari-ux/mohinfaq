import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/infaq.dart';

Map<String, dynamic> row(
        {dynamic lat = 3.5, dynamic lng = 103.4, String? remark}) =>
    {
      'id': 'abc',
      'name': 'Ali',
      'phone_number': '0123456789',
      'address': 'Kuantan',
      'remark': remark,
      'latitude': lat,
      'longitude': lng,
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': null,
    };

void main() {
  group('fromMap', () {
    test('menerima lat/lng int, double dan String', () {
      final a = Infaq.fromMap(row(lat: 3, lng: 103));
      expect(a.latitude, 3.0);
      expect(a.longitude, 103.0);
      final b = Infaq.fromMap(row(lat: 3.25, lng: 103.5));
      expect([b.latitude, b.longitude], [3.25, 103.5]);
      final c = Infaq.fromMap(row(lat: '3.25', lng: '103.5'));
      expect([c.latitude, c.longitude], [3.25, 103.5]);
      expect(c.remark, isNull);
      expect(c.createdAt, DateTime.utc(2026, 12, 1));
      expect(c.updatedAt, isNull);
    });

    test('tryFromMap pulang null untuk lat/lng null atau rosak, tidak melontar',
        () {
      expect(Infaq.tryFromMap(row(lat: null)), isNull);
      expect(Infaq.tryFromMap(row(lng: 'abc')), isNull);
      expect(Infaq.tryFromMap({...row(), 'id': null}), isNull);
      expect(Infaq.tryFromMap(row()), isNotNull);
    });
  });

  group('toInsertMap / toUpdateMap', () {
    test('kunci tepat, remark null kekal sebagai kunci', () {
      final i = Infaq.fromMap(row());
      expect(i.toInsertMap().keys.toSet(), {
        'name',
        'phone_number',
        'address',
        'remark',
        'latitude',
        'longitude'
      });
      expect(i.toInsertMap().containsKey('remark'), isTrue);
      final u = i.toUpdateMap();
      expect(u.keys.toSet(), {
        'name',
        'phone_number',
        'address',
        'remark',
        'latitude',
        'longitude',
        'updated_at'
      });
      expect(u.containsKey('id') || u.containsKey('created_at'), isFalse);
      final ts = DateTime.parse(u['updated_at'] as String);
      expect(ts.isUtc, isTrue);
    });
  });

  group('pusingan balik & copyWith', () {
    test('fromMap(toInsertMap) kekal sama', () {
      final i = Infaq.fromMap(row(remark: 'nota'));
      final j = Infaq.fromMap({...i.toInsertMap(), 'id': i.id});
      expect(j.name, i.name);
      expect(j.phoneNumber, i.phoneNumber);
      expect(j.address, i.address);
      expect(j.remark, i.remark);
      expect(j.latitude, i.latitude);
      expect(j.longitude, i.longitude);
    });

    test('copyWith: remark kekal bila tidak diberi, kosong bila diberi null',
        () {
      final i = Infaq.fromMap(row(remark: 'nota'));
      expect(i.copyWith(name: 'Abu').remark, 'nota');
      expect(i.copyWith(remark: null).remark, isNull);
      expect(i.copyWith(remark: 'baru').remark, 'baru');
    });
  });
}
