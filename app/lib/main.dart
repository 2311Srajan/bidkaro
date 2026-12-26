import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'cubit/auth_cubit.dart';
import 'cubit/items_cubit.dart';
import 'data/api.dart';
import 'ui/common.dart';
import 'ui/items_page.dart';

void main() => runApp(BidKaroApp(api: Api()));

class BidKaroApp extends StatelessWidget {
  const BidKaroApp({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) => RepositoryProvider.value(
    value: api,
    child: MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AuthCubit(api)),
        BlocProvider(create: (_) => ItemsCubit(api)..refresh()),
      ],
      child: MaterialApp(
        title: 'BidKaro',
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        home: const ItemsPage(),
      ),
    ),
  );
}
