import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'item.dart';

/// A failed request, with a message that can be shown to the user.
class ApiException implements Exception {
  const ApiException(this.message, {this.code = 'NETWORK'});
  final String message;

  /// The server's error code, for example BID_TOO_LOW.
  final String code;
}

class Api {
  Api({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment(
      'API_URL',
      // How an Android emulator reaches the computer it runs on.
      defaultValue: 'http://10.0.2.2:3000',
    ),
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  /// Set after login. Kept in memory only, so closing the app logs out.
  String? _token;

  Future<List<Item>> items({String search = '', String? category}) => _send(
    'GET',
    '/api/items',
    query: {if (search.isNotEmpty) 'search': search, 'category': ?category},
    read: (json) => _list(json, Item.fromJson),
  );

  Future<Item> item(int id) => _send('GET', '/api/items/$id', read: _item);

  Future<Item> placeBid(int itemId, int amount) => _send(
    'POST',
    '/api/items/$itemId/bids',
    body: {'amount': amount},
    read: _item,
  );

  Future<Item> sell({
    required String title,
    required String description,
    required String category,
    required int startPrice,
    required int minStep,
    required int durationHours,
  }) => _send(
    'POST',
    '/api/items',
    body: {
      'title': title,
      'description': description,
      'category': category,
      'startPrice': startPrice,
      'minStep': minStep,
      'durationHours': durationHours,
    },
    read: _item,
  );

  Future<List<MyBid>> myBids() =>
      _send('GET', '/api/me/bids', read: (json) => _list(json, MyBid.fromJson));

  Future<User> login(String email, String password) =>
      _signIn('/api/login', {'email': email, 'password': password});

  Future<User> register(String name, String email, String password) => _signIn(
    '/api/register',
    {'name': name, 'email': email, 'password': password},
  );

  void logout() => _token = null;

  /// Sends the item again every time someone bids on it.
  /// The server keeps the response open and writes one `data:` line per change.
  /// Built from stream steps, not `async*`: cancelling an `async*` stream that is
  /// waiting for data does nothing until the next event, so closing the page
  /// would leave the connection open.
  Stream<Item> watch(int itemId) {
    final request = http.Request('GET', _uri('/api/items/$itemId/live'));
    return Stream.fromFuture(_client.send(request).timeout(timeout))
        .asyncExpand<List<int>>((response) {
          if (response.statusCode == 200) return response.stream;
          throw const ApiException('Live updates are not available');
        })
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .where((line) => line.startsWith('data: '))
        .map((line) => _item(jsonDecode(line.substring(6))));
  }

  Future<User> _signIn(String path, Map<String, dynamic> body) => _send(
    'POST',
    path,
    body: body,
    read: (json) {
      final map = json as Map<String, dynamic>;
      final user = map['user'] as Map<String, dynamic>;
      _token = map['token'] as String;
      return User(id: user['id'] as int, name: user['name'] as String);
    },
  );

  static Item _item(Object? json) =>
      Item.fromJson(json as Map<String, dynamic>);

  static List<T> _list<T>(
    Object? json,
    T Function(Map<String, dynamic>) read,
  ) => [
    for (final row in json as List<dynamic>) read(row as Map<String, dynamic>),
  ];

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse(
    '$baseUrl$path',
  ).replace(queryParameters: query == null || query.isEmpty ? null : query);

  /// Every request goes through here, so errors are handled in one place.
  Future<T> _send<T>(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    required T Function(Object? json) read,
  }) async {
    final request = http.Request(method, _uri(path, query));
    if (_token case final token?) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const ApiException('The server is taking too long. Try again.');
    } on Exception {
      throw const ApiException('No connection. Check your internet.');
    }
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode < 300) return read(json);
      final error = json as Map<String, dynamic>;
      throw ApiException(
        error['message'] as String,
        code: error['error'] as String,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      // Not the JSON we expect. A wrong type throws a TypeError, not an Exception.
      throw const ApiException('The server sent something unexpected.');
    }
  }
}
