import 'package:flutter_test/flutter_test.dart';
import 'package:mohinfaq/models/activity.dart';
import 'package:mohinfaq/providers/activity_providers.dart';

import '../helpers/mock_supabase.dart';

void main() {
  late FakeSupabase fake;
  late ActivityRepository repo;

  ActivityRepository make(dynamic Function(Sent) r, [int status = 200]) {
    fake = FakeSupabase((s) => jsonResp(r(s), status));
    return repo = ActivityRepository(fake.client);
  }

  test('setCurrent: POST rpc/set_current_activity dengan p_id int', () async {
    make((_) => null, 204);
    await repo.setCurrent('5');
    final s = fake.sent.single;
    expect(s.method, 'POST');
    expect(s.url.path, '/rest/v1/rpc/set_current_activity');
    expect(s.json, {'p_id': 5});
  });

  test('setCurrent: 42501 -> mesej BM admin sahaja', () async {
    make((_) => {'code': '42501', 'message': 'x'}, 403);
    await expectLater(
      repo.setCurrent('5'),
      throwsA(predicate(
          (e) => e.toString() == 'Hanya admin boleh mengurus aktiviti.')),
    );
  });

  test('fetchAll: langkau baris tanpa id, semasa dahulu', () async {
    make((_) => [
          {'id': 1, 'name': 'A', 'is_current': true},
          {'name': 'rosak'},
          {'id': 2, 'name': 'B', 'is_current': false},
        ]);
    final list = await repo.fetchAll();
    final s = fake.sent.single;
    expect(s.url.path, '/rest/v1/activities');
    expect(s.url.queryParameters['order'], startsWith('is_current.desc'));
    expect(list.map((a) => a.id), ['1', '2']);
    expect(list.first.isCurrent, isTrue);
  });

  test('create: POST tanpa is_current; 23505 -> nama sudah wujud', () async {
    make((_) => {'id': 9, 'name': 'Baru', 'is_current': false}, 201);
    final a = await repo.create(const Activity(id: '', name: ' Baru '));
    expect(fake.sent.single.json['name'], 'Baru');
    expect(fake.sent.single.json.containsKey('is_current'), isFalse);
    expect(a.id, '9');

    make((_) => {'code': '23505', 'message': 'dup'}, 409);
    await expectLater(
      repo.create(const Activity(id: '', name: 'Baru')),
      throwsA(
          predicate((e) => e.toString() == 'Nama aktiviti ini sudah wujud.')),
    );
  });

  test('update: PATCH ikut id', () async {
    make((_) => {'id': 3, 'name': 'X', 'is_current': false});
    await repo.update(const Activity(id: '3', name: 'X'));
    expect(fake.sent.single.method, 'PATCH');
    expect(fake.sent.single.url.queryParameters['id'], 'eq.3');
  });
}
