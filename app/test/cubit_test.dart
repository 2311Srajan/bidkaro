import 'dart:async';

import 'package:bidkaro/cubit/item_cubit.dart';
import 'package:bidkaro/cubit/items_cubit.dart';
import 'package:bidkaro/data/api.dart';
import 'package:bidkaro/data/item.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  late FakeApi api;
  setUp(() => api = FakeApi());

  ItemCubit openItem() {
    final cubit = ItemCubit(api, 1, reconnectAfter: Duration.zero);
    addTearDown(cubit.close);
    return cubit;
  }

  test('a slow old search cannot replace a newer one', () async {
    api.searches['cam'] = Completer();
    api.searches['camera'] = Completer();
    final cubit = ItemsCubit(api);
    addTearDown(cubit.close);
    final first = cubit.search('cam');
    final second = cubit.search('camera');
    api.searches['camera']!.complete([sampleItem(title: 'New result')]);
    await second;
    api.searches['cam']!.complete([sampleItem(title: 'Old result')]);
    await first;
    expect(cubit.state.items!.single.title, 'New result');
  });

  test('a failed refresh keeps the old list', () async {
    final cubit = ItemsCubit(api);
    addTearDown(cubit.close);
    await cubit.refresh();
    api.error = const ApiException('offline');
    await cubit.refresh();
    expect(cubit.state.items, hasLength(1));
    expect(cubit.state.error, 'offline');
  });

  test('a live update changes the price', () async {
    final cubit = openItem();
    await cubit.open();
    api.streams.single.add(sampleItem(price: 1500, bids: 2));
    await pumpEventQueue();
    expect(cubit.state.item!.price, 1500);
  });

  test('an old reply cannot replace a newer live update', () async {
    final cubit = openItem();
    await cubit.open();
    api.streams.single.add(sampleItem(price: 1500, bids: 2));
    await pumpEventQueue();
    api.current = sampleItem(price: 1000, bids: 1);
    await cubit.refresh();
    expect(cubit.state.item!.price, 1500);
  });

  test('live updates reconnect and catch up', () async {
    final cubit = openItem();
    await cubit.open();
    api.current = sampleItem(price: 2000, bids: 3);
    await api.streams.single.close();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.streams, hasLength(2));
    expect(cubit.state.item!.price, 2000);
  });

  test('a double tap sends one bid', () async {
    final cubit = openItem();
    await cubit.open();
    api.holdBid = Completer<Item>();
    final first = cubit.bid(1000);
    expect(await cubit.bid(1000), isNotNull);
    api.holdBid!.complete(sampleItem(price: 1000, bids: 1));
    expect(await first, isNull);
    expect(api.bidsSent, [1000]);
    expect(cubit.state.bidding, isFalse);
  });
}
