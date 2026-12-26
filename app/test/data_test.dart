import 'dart:async';
import 'dart:convert';

import 'package:bidkaro/data/api.dart';
import 'package:bidkaro/data/item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Api answering(int status, String body) => Api(
  baseUrl: 'http://test',
  client: MockClient(
    (_) async => http.Response.bytes(utf8.encode(body), status),
  ),
);

Matcher fails(String code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

void main() {
  test('rupees use Indian digit grouping', () {
    expect(rupees(999), '₹999');
    expect(rupees(1000), '₹1,000');
    expect(rupees(150000), '₹1,50,000');
    expect(rupees(10000000), '₹1,00,00,000');
  });

  test('time left is short and readable', () {
    expect(timeLeft(const Duration(days: 1, hours: 4)), '1d 4h');
    expect(timeLeft(const Duration(hours: 3, minutes: 20)), '3h 20m');
    expect(timeLeft(const Duration(minutes: 4, seconds: 5)), '4m 05s');
    expect(timeLeft(Duration.zero), 'Ended');
  });

  test('the server\'s reason for refusing a bid is kept', () {
    final api = answering(
      409,
      '{"error":"BID_TOO_LOW","message":"Bid at least ₹1,100"}',
    );
    expect(api.placeBid(1, 1000), fails('BID_TOO_LOW'));
  });

  test('a reply that is not what we expect becomes a clear error', () {
    expect(answering(502, '<html>').items(), fails('NETWORK'));
    expect(answering(200, '[{"id":"one"}]').items(), fails('NETWORK'));
  });

  test('a lost connection becomes a clear error', () {
    final api = Api(
      baseUrl: 'http://test',
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(api.items(), fails('NETWORK'));
  });

  test('the token is sent after login and forgotten after logout', () async {
    final sent = <String?>[];
    final api = Api(
      baseUrl: 'http://test',
      client: MockClient((request) async {
        sent.add(request.headers['Authorization']);
        return request.url.path == '/api/login'
            ? http.Response('{"token":"abc","user":{"id":1,"name":"R"}}', 200)
            : http.Response('[]', 200);
      }),
    );
    await api.login('r@example.com', 'password');
    await api.items();
    api.logout();
    await api.items();
    expect(sent, [null, 'Bearer abc', null]);
  });

  test('closing an item closes its live connection', () async {
    var closed = false;
    final body = StreamController<List<int>>(onCancel: () => closed = true);
    final api = Api(
      baseUrl: 'http://test',
      client: MockClient.streaming(
        (_, _) async => http.StreamedResponse(body.stream, 200),
      ),
    );
    final live = api.watch(1).listen((_) {});
    await pumpEventQueue();
    await live.cancel();
    expect(closed, isTrue);
  });
}
