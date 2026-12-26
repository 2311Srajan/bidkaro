import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/items_cubit.dart';
import '../data/item.dart';
import 'common.dart';
import 'item_page.dart';
import 'my_bids_page.dart';
import 'sell_page.dart';

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});
  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  Timer? _typing;

  @override
  void dispose() {
    _typing?.cancel();
    super.dispose();
  }

  /// Waits for a short pause in typing instead of searching on every letter.
  void _search(String text) {
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 300), () {
      context.read<ItemsCubit>().search(text);
    });
  }

  Future<void> _open(Widget page, {bool login = false}) async {
    if (login && !await ensureLogin(context)) return;
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await context.read<ItemsCubit>().refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthCubit>().state;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'BidKaro',
          style: TextStyle(fontWeight: FontWeight.w800, color: green),
        ),
        actions: [
          TextButton(
            onPressed: () => _open(const MyBidsPage(), login: true),
            child: const Text('My bids'),
          ),
          if (user != null)
            IconButton(
              tooltip: 'Log out ${user.name}',
              icon: const Icon(Icons.logout),
              onPressed: context.read<AuthCubit>().logout,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const SellPage(), login: true),
        icon: const Icon(Icons.add),
        label: const Text('Sell'),
      ),
      body: BlocBuilder<ItemsCubit, ItemsState>(
        builder: (context, state) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextField(
                onChanged: _search,
                decoration: const InputDecoration(
                  hintText: 'Search items',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final category in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(category),
                        selected: state.category == category,
                        onSelected: (on) => context.read<ItemsCubit>().pick(
                          on ? category : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _results(state)),
          ],
        ),
      ),
    );
  }

  Widget _results(ItemsState state) {
    final cubit = context.read<ItemsCubit>();
    final items = state.items;
    if (items == null) {
      return state.error == null
          ? const Center(child: CircularProgressIndicator())
          : MessageView(
              icon: Icons.cloud_off_outlined,
              text: state.error!,
              action: 'Try again',
              onAction: cubit.refresh,
            );
    }
    return Column(
      children: [
        if (state.error case final error?)
          ListTile(
            tileColor: const Color(0xFFFCEEEE),
            title: Text(error),
            trailing: TextButton(
              onPressed: cubit.refresh,
              child: const Text('Retry'),
            ),
          ),
        Expanded(
          child: items.isEmpty
              ? MessageView(
                  icon: Icons.search_off,
                  text: 'Nothing here yet.',
                  action: 'Check again',
                  onAction: cubit.refresh,
                )
              : RefreshIndicator(
                  onRefresh: cubit.refresh,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: items.length,
                    itemBuilder: (_, i) => ItemCard(
                      key: ValueKey(items[i].id),
                      item: items[i],
                      onTap: () => _open(ItemPage(itemId: items[i].id)),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class ItemCard extends StatelessWidget {
  const ItemCard({super.key, required this.item, required this.onTap});
  final Item item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFE3F0EA),
              child: Icon(categoryIcon(item.category), color: green),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  // Wrap, not Row: large text moves to the next line.
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        rupees(item.price),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        bidCountText(item.bidCount),
                        style: const TextStyle(color: soft),
                      ),
                      Countdown(item: item),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String bidCountText(int count) => switch (count) {
  0 => 'No bids yet',
  1 => '1 bid',
  _ => '$count bids',
};
