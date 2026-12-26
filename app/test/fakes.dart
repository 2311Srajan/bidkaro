import 'dart:async';

import 'package:bidkaro/data/api.dart';
import 'package:bidkaro/data/item.dart';

Item sampleItem({
  int id = 1,
  String title = 'Old camera',
  int? price,
  int bids = 0,
  int? leader,
  bool ended = false,
  Duration left = const Duration(hours: 5, seconds: 30),
}) => Item(
  id: id,
  title: title,
  description: 'Works well',
  category: 'Cameras',
  sellerId: 99,
  sellerName: 'Asha',
  startPrice: 1000,
  currentPrice: price,
  nextBid: price == null ? 1000 : price + 100,
  bidCount: bids,
  highestBidderId: leader,
  highestBidderName: leader == null ? null : 'Person $leader',
  endsAt: DateTime.now().add(left),
  ended: ended,
);

/// Stands in for the server. Tests set what it answers.
class FakeApi extends Api {
  List<Item> list = [sampleItem()];
  Item current = sampleItem();
  Object? error;
  Completer<Item>? holdBid;
  final searches = <String, Completer<List<Item>>>{};
  final bidsSent = <int>[];
  final streams = <StreamController<Item>>[];

  T _answer<T>(T value) => error == null ? value : throw error!;

  @override
  Future<List<Item>> items({String search = '', String? category}) async =>
      searches[search]?.future ?? Future.value(_answer(list));

  @override
  Future<Item> item(int id) async => _answer(current);

  @override
  Future<Item> placeBid(int itemId, int amount) async {
    bidsSent.add(amount);
    if (holdBid case final hold?) return hold.future;
    return current = _answer(sampleItem(price: amount, bids: 5, leader: 7));
  }

  @override
  Stream<Item> watch(int itemId) {
    streams.add(StreamController<Item>());
    return streams.last.stream;
  }

  @override
  Future<User> login(String email, String password) async =>
      _answer(const User(id: 7, name: 'Ravi'));
}
