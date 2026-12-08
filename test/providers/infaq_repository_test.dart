import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:mohinfaq/models/infaq.dart';
import 'package:mohinfaq/providers/infaq_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockHttpClient extends Mock implements http.Client {}

class Sent {
  Sent(this.method, this.url, this.headers, this.body);
  final String method;
  final Uri url;
  final Map<String, String>? headers;
  final Object? body;
  Map<String, dynamic> get json =>
      jsonDecode(body as String) as Map<String, dynamic>;
}

Map<String, dynamic> dbRow({
  String id = 'id-1',
  dynamic lat = 3.5,
  dynamic lng = 103.4,
  String? remark,
}) =>
    {
      'id': id,
      'name': 'Ali',
      'phone_number': '0123456789',
      'address': 'Kuantan',
      'remark': remark,
      'latitude': lat,
      'longitude': lng,
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': null,
    };

http.Response jsonResp(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  late MockHttpClient mock;
  late InfaqRepository repo;
  late List<Sent> sent;

  void stubAll(http.Response Function(Sent) respond) {
    when(() => mock.send(any())).thenAnswer((i) async {
      final req = i.positionalArguments.first as http.Request;
      final s = Sent(req.method, req.url, req.headers, req.body);
      sent.add(s);
      final r = respond(s);
      return http.StreamedResponse(
        Stream.value(r.bodyBytes),
        r.statusCode,
        headers: r.headers,
        request: req,
      );
    });
  }

  setUpAll(() => registerFallbackValue(http.Request('GET', Uri())));

  setUp(() {
    mock = MockHttpClient();
    sent = [];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      httpClient: mock,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    repo = InfaqRepository(client);
  });

  test(
      'fetchAll: GET, laluan betul, susun created_at desc, langkau baris rosak',
      () async {
    stubAll((_) => jsonResp([
          dbRow(id: 'a'),
          dbRow(id: 'b', lat: null),
          dbRow(id: 'c', lng: 'xyz'),
          dbRow(id: 'd', lat: '3.25', lng: 103),
        ]));

    final list = await repo.fetchAll();

    expect(sent.single.method, 'GET');
    expect(sent.single.url.path, '/rest/v1/infaq_locations');
    expect(sent.single.url.queryParameters['order'],
        startsWith('created_at.desc'));
    expect(list.map((e) => e.id), ['a', 'd']);
    expect(list.last.latitude, 3.25);
  });

  test('insert: POST dengan badan toInsertMap, hurai balasan', () async {
    stubAll((_) => jsonResp(dbRow(id: 'baru', remark: 'nota'), 201));

    final r = await repo.insert(
      name: 'Ali',
      phoneNumber: '0123456789',
      address: 'Kuantan',
      remark: 'nota',
      latitude: 3.5,
      longitude: 103.4,
    );

    final s = sent.single;
    expect(s.method, 'POST');
    expect(s.url.path, '/rest/v1/infaq_locations');
    expect(s.json, {
      'name': 'Ali',
      'phone_number': '0123456789',
      'address': 'Kuantan',
      'remark': 'nota',
      'latitude': 3.5,
      'longitude': 103.4,
    });
    expect(s.headers?['Prefer'], contains('return=representation'));
    expect(r.id, 'baru');
    expect(r.remark, 'nota');
  });

  test('update: PATCH ke id betul, badan ada updated_at, tiada id', () async {
    stubAll((_) => jsonResp(dbRow(id: 'x', remark: null)));
    final item = Infaq.fromMap(dbRow(id: 'x', remark: 'lama'))
        .copyWith(remark: null, name: 'Abu');

    final r = await repo.update(item);

    final s = sent.single;
    expect(s.method, 'PATCH');
    expect(s.url.path, '/rest/v1/infaq_locations');
    expect(s.url.queryParameters['id'], 'eq.x');
    expect(s.json['name'], 'Abu');
    expect(s.json.containsKey('remark'), isTrue);
    expect(s.json['remark'], isNull);
    expect(s.json.containsKey('updated_at'), isTrue);
    expect(s.json.containsKey('id'), isFalse);
    expect(r.id, 'x');
  });

  test('delete: DELETE ke id betul, berjaya bila 1 baris dipadam', () async {
    stubAll((_) => jsonResp([
          {'id': 'x'}
        ]));

    await repo.delete('x');

    expect(sent.single.method, 'DELETE');
    expect(sent.single.url.queryParameters['id'], 'eq.x');
  });

  test('delete: 0 baris (cth RLS menyekat) -> gagal', () async {
    stubAll((_) => jsonResp([]));

    expect(() => repo.delete('x'), throwsA(isA<StateError>()));
  });
}
