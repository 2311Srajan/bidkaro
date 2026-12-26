import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/item_cubit.dart';
import '../data/api.dart';
import '../data/item.dart';
import 'common.dart';
import 'items_page.dart';

class ItemPage extends StatelessWidget {
  const ItemPage({super.key, required this.itemId});
  final int itemId;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => ItemCubit(context.read<Api>(), itemId)..open(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Item')),
      body: BlocBuilder<ItemCubit, ItemState>(
        builder: (context, state) => switch (state) {
          ItemState(:final item?) => _ItemView(item: item, state: state),
          ItemState(:final error?) => MessageView(
            icon: Icons.cloud_off_outlined,
            text: error,
            action: 'Try again',
            onAction: context.read<ItemCubit>().refresh,
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    ),
  );
}

class _ItemView extends StatelessWidget {
  const _ItemView({required this.item, required this.state});
  final Item item;
  final ItemState state;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthCubit>().state;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          item.title,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '${item.category} · Sold by ${item.sellerName}',
          style: const TextStyle(color: soft),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.bidCount == 0 ? 'Starting price' : 'Highest bid',
                  style: const TextStyle(color: soft),
                ),
                Text(
                  rupees(item.price),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            Countdown(item: item, onEnd: context.read<ItemCubit>().refresh),
          ],
        ),
        const SizedBox(height: 16),
        _action(user),
        if (item.description.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(item.description),
        ],
        const SizedBox(height: 24),
        Text(
          bidCountText(item.bidCount),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        for (final bid in item.bids)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(bid.bidderName),
            trailing: Text(rupees(bid.amount)),
          ),
      ],
    );
  }

  Widget _action(User? user) {
    final mine = user != null && user.id == item.highestBidderId;
    if (item.ended) {
      return _Banner(
        mine
            ? 'You won this item'
            : item.bidCount == 0
            ? 'Ended with no bids'
            : 'Sold to ${item.highestBidderName}',
        good: mine,
      );
    }
    if (user?.id == item.sellerId) {
      return const _Banner('This is your item');
    }
    if (mine) return const _Banner('You have the highest bid', good: true);
    return _BidForm(item: item, busy: state.bidding);
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, {this.good = false});
  final String text;
  final bool good;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: good ? const Color(0xFFDDF1E7) : const Color(0xFFE9ECEA),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

class _BidForm extends StatefulWidget {
  const _BidForm({required this.item, required this.busy});
  final Item item;
  final bool busy;

  @override
  State<_BidForm> createState() => _BidFormState();
}

class _BidFormState extends State<_BidForm> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _bid() async {
    final cubit = context.read<ItemCubit>();
    // An empty box means the lowest allowed bid, which the hint shows.
    // Read it before login: the price could change while the user logs in,
    // and nobody should bid more than the number they saw.
    final amount = _amount.text.isEmpty
        ? widget.item.nextBid
        : int.parse(_amount.text);
    if (amount < widget.item.nextBid) {
      showNote(context, 'Bid at least ${rupees(widget.item.nextBid)}');
      return;
    }
    if (!await ensureLogin(context)) return;
    final problem = await cubit.bid(amount);
    if (!mounted) return;
    if (problem == null) _amount.clear();
    showNote(context, problem ?? 'You have the highest bid');
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          decoration: InputDecoration(
            labelText: 'Your bid',
            hintText: '${widget.item.nextBid}',
            helperText: 'At least ${rupees(widget.item.nextBid)}',
            floatingLabelBehavior: FloatingLabelBehavior.always,
            prefixText: '₹ ',
          ),
        ),
      ),
      const SizedBox(width: 12),
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: FilledButton(
          onPressed: widget.busy ? null : _bid,
          child: Text(widget.busy ? 'Sending' : 'Place bid'),
        ),
      ),
    ],
  );
}
