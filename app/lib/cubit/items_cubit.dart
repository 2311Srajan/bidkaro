import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api.dart';
import '../data/item.dart';

class ItemsState {
  const ItemsState({
    this.items,
    this.error,
    this.search = '',
    this.category,
  });

  /// Null until the first load succeeds.
  final List<Item>? items;
  final String? error;
  final String search;
  final String? category;
}

class ItemsCubit extends Cubit<ItemsState> {
  ItemsCubit(this._api) : super(const ItemsState());
  final Api _api;
  int _latest = 0;

  Future<void> search(String text) => _load(text.trim(), state.category);
  Future<void> pick(String? category) => _load(state.search, category);
  Future<void> refresh() => _load(state.search, state.category);

  Future<void> _load(String search, String? category) async {
    // Replies can arrive out of order when the user types fast.
    // Only the reply to the newest request may change the screen.
    final request = ++_latest;
    emit(ItemsState(items: state.items, search: search, category: category));
    List<Item>? items = state.items;
    String? error;
    try {
      items = await _api.items(search: search, category: category);
    } on ApiException catch (e) {
      error = e.message; // the old list stays on screen
    }
    if (isClosed || request != _latest) return;
    emit(
      ItemsState(
        items: items,
        error: error,
        search: search,
        category: category,
      ),
    );
  }
}
