import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockHttpClient extends Mock implements http.Client {}

class Sent {
  Sent(this.method, this.url, this.headers, this.body);
  final String method;
  final Uri url;
  final Map<String, String> headers;
  final String body;
  dynamic get json => jsonDecode(body);
}

http.Response jsonResp(Object? body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// SupabaseClient sebenar dengan http.Client palsu; tiada sambungan rangkaian.
class FakeSupabase {
  FakeSupabase(this.respond) {
    registerFallbackValue(http.Request('GET', Uri()));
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

  final http.Response Function(Sent) respond;
  final MockHttpClient mock = MockHttpClient();
  final List<Sent> sent = [];

  late final SupabaseClient client = SupabaseClient(
    'https://example.supabase.co',
    'test-anon-key',
    httpClient: mock,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}
