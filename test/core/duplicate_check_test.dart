import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/core/duplicate_check.dart';
import 'package:mohinfaq/models/recipient.dart';

Recipient r(String id, String name, String phone, double lat, double lng) =>
    Recipient(
      id: id,
      name: name,
      phoneNumber: phone,
      address: 'x',
      latitude: lat,
      longitude: lng,
    );

void main() {
  final all = [
    r('1', 'Ali Bin Abu', '012-345 6789', 3.5, 103.4),
    r('2', 'Siti', '019 111 2222', 3.6, 103.5),
    r('3', 'Kosong', '', 3.7, 103.6),
  ];

  List<String> ids(List<Recipient> l) => l.map((e) => e.id).toList();

  test('telefon sama selepas buang ruang dan sengkang', () {
    expect(ids(findSimilarRecipients(all, phone: '0123456789')), ['1']);
    expect(ids(findSimilarRecipients(all, phone: '012 345-6789')), ['1']);
  });

  test('nama sama abaikan huruf besar dan ruang', () {
    expect(ids(findSimilarRecipients(all, name: '  ALI  bin   abu ')), ['1']);
    expect(findSimilarRecipients(all, name: 'Ali Abu'), isEmpty);
  });

  test('jarak kurang 50 m padan, 100 m tidak', () {
    // 0.0003 darjah latitud ~ 33 m; 0.001 ~ 111 m.
    expect(ids(findSimilarRecipients(all, lat: 3.5003, lng: 103.4)), ['1']);
    expect(findSimilarRecipients(all, lat: 3.501, lng: 103.4), isEmpty);
  });

  test('medan kosong atau null tidak memadan telefon/nama kosong', () {
    expect(findSimilarRecipients(all, phone: '', name: ''), isEmpty);
    expect(findSimilarRecipients(all), isEmpty);
    expect(findSimilarRecipients(all, phone: ' - '), isEmpty);
  });

  test('padanan berganda hanya sekali dan ikut susunan', () {
    final res = findSimilarRecipients(all,
        name: 'siti', phone: '0123456789', lat: 3.7, lng: 103.6);
    expect(ids(res), ['1', '2', '3']);
  });

  test('distanceMeters anggaran betul', () {
    final d = distanceMeters(3.5, 103.4, 3.501, 103.4);
    expect(d, closeTo(111.2, 1));
  });
}
