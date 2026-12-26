import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/item.dart';
import 'common.dart';
import 'item_page.dart';

class MyBidsPage extends StatefulWidget {
  const MyBidsPage({super.key});
  @override
  State<MyBidsPage> createState() => _MyBidsPageState();
}

class _MyBidsPageState extends State<MyBidsPage> {
  late Future<List<MyBid>> _bids = context.read<Api>().myBids();

  void _reload() {
    final bids = context.read<Api>().myBids();
    setState(() => _bids = bids);
  }

  Future<void> _open(int itemId) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ItemPage(itemId: itemId)));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My bids')),
    body: FutureBuilder(
      future: _bids,
      builder: (context, result) {
        if (result.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (result.error case final error?) {
          return MessageView(
            icon: Icons.cloud_off_outlined,
            text: error is ApiException ? error.message : 'Could not load',
            action: 'Try again',
            onAction: _reload,
          );
        }
        final bids = result.data!;
        if (bids.isEmpty) {
          return MessageView(
            icon: Icons.gavel_outlined,
            text: 'You have not bid on anything yet.',
            action: 'Find something',
            onAction: () => Navigator.of(context).pop(),
          );
        }
        return ListView(
          children: [
            for (final bid in bids)
              ListTile(
                title: Text(bid.item.title),
                subtitle: Text(
                  'Your bid ${rupees(bid.amount)} · Now ${rupees(bid.item.price)}',
                ),
                trailing: StandingLabel(bid.standing),
                onTap: () => _open(bid.item.id),
              ),
          ],
        );
      },
    ),
  );
}

class StandingLabel extends StatelessWidget {
  const StandingLabel(this.standing, {super.key});
  final Standing standing;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (standing) {
      Standing.leading => ('Leading', green),
      Standing.outbid => ('Outbid', red),
      Standing.won => ('Won', green),
      Standing.lost => ('Lost', soft),
    };
    return Text(
      text,
      style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14),
    );
  }
}
