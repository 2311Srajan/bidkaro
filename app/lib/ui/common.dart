import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/auth_cubit.dart';
import '../data/item.dart';
import 'login_page.dart';

const categories = ['Gaming', 'Cameras', 'Watches', 'Collectibles', 'Other'];

const green = Color(0xFF0B6E4F);
const red = Color(0xFFB3261E);
const soft = Color(0xFF5C6660);

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
  scaffoldBackgroundColor: const Color(0xFFF6F8F6),
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(),
  ),
);

IconData categoryIcon(String category) => switch (category) {
  'Gaming' => Icons.sports_esports_outlined,
  'Cameras' => Icons.photo_camera_outlined,
  'Watches' => Icons.watch_outlined,
  'Collectibles' => Icons.emoji_events_outlined,
  _ => Icons.inventory_2_outlined,
};

/// Opens the login page if needed. True if the user is logged in at the end.
Future<bool> ensureLogin(BuildContext context) async {
  final auth = context.read<AuthCubit>();
  if (auth.state == null) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const LoginPage()));
  }
  return auth.state != null;
}

void showNote(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Counts down every second and calls [onEnd] once when it reaches zero.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.item, this.onEnd});
  final Item item;
  final VoidCallback? onEnd;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;

  Duration get _left => widget.item.endsAt.difference(DateTime.now());
  bool get _running => !widget.item.ended && _left > Duration.zero;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(Countdown old) {
    super.didUpdateWidget(old);
    _start(); // a late bid can extend an auction
  }

  void _start() {
    _timer?.cancel();
    if (!_running) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {});
      if (!_running) {
        timer.cancel();
        widget.onEnd?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urgent = _running && _left < const Duration(minutes: 10);
    return Text(
      _running ? timeLeft(_left) : 'Ended',
      style: TextStyle(
        color: urgent ? red : soft,
        fontWeight: urgent ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }
}

/// A full-page message with one button, for errors and empty lists.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.text,
    required this.action,
    required this.onAction,
  });
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: soft),
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    ),
  );
}
