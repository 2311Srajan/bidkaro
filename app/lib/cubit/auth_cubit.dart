import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/api.dart';
import '../data/item.dart';

/// The logged-in user, or null.
class AuthCubit extends Cubit<User?> {
  AuthCubit(this._api) : super(null);
  final Api _api;

  Future<void> login(String email, String password) async =>
      emit(await _api.login(email, password));

  Future<void> register(String name, String email, String password) async =>
      emit(await _api.register(name, email, password));

  void logout() {
    _api.logout();
    emit(null);
  }
}
