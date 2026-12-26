import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api.dart';
import '../data/item.dart';

class ItemState {
  const ItemState({this.item, this.error, this.bidding = false});
  final Item? item;
  final String? error;

  /// True while a bid is on its way, so the button can be switched off.
  final bool bidding;
}

/// One open item: loads it, keeps it live, and places bids.
class ItemCubit extends Cubit<ItemState> {
  ItemCubit(
    this._api,
    this.itemId, {
    this.reconnectAfter = const Duration(seconds: 3),
  }) : super(const ItemState());

  final Api _api;
  final int itemId;
  final Duration reconnectAfter;
  StreamSubscription<Item>? _live;
  Timer? _reconnect;

  Future<void> open() async {
    _listen();
    await refresh();
  }

  Future<void> refresh() async {
    try {
      _show(await _api.item(itemId));
    } on ApiException catch (e) {
      if (!isClosed) {
        emit(
          ItemState(item: state.item, error: e.message, bidding: state.bidding),
        );
      }
    }
  }

  /// Returns null if the bid was accepted, or the reason it was not.
  Future<String?> bid(int amount) async {
    if (state.bidding) return 'Your last bid is still being sent';
    emit(ItemState(item: state.item, bidding: true));
    String? problem;
    try {
      final item = await _api.placeBid(itemId, amount);
      if (isClosed) return null;
      emit(ItemState(item: _newer(item), bidding: true));
    } on ApiException catch (e) {
      problem = e.message;
      // Someone may have bid first, so show the price as it is now.
      // After a lost connection this also shows whether the bid got through.
      await refresh();
    }
    if (!isClosed) emit(ItemState(item: state.item, error: state.error));
    return problem;
  }

  void _listen() {
    _live = _api
        .watch(itemId)
        .listen(
          _show,
          onError: (Object _) => _listenAgain(),
          onDone: _listenAgain,
          cancelOnError: true,
        );
  }

  void _listenAgain() {
    if (isClosed) return;
    _reconnect?.cancel();
    _reconnect = Timer(reconnectAfter, () {
      if (isClosed) return;
      _listen();
      refresh(); // catch up on anything missed while disconnected
    });
  }

  void _show(Item item) {
    if (!isClosed) emit(ItemState(item: _newer(item), bidding: state.bidding));
  }

  /// A slow reply can arrive after a newer live update. Bids only ever go up,
  /// so the one with more bids is the newer one.
  Item _newer(Item item) {
    final shown = state.item;
    return shown != null && shown.bidCount > item.bidCount ? shown : item;
  }

  @override
  Future<void> close() {
    _reconnect?.cancel();
    // Not awaited: cancelling waits for the open connection to finish.
    unawaited(_live?.cancel());
    return super.close();
  }
}
