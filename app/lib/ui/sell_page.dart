import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import 'common.dart';

class SellPage extends StatefulWidget {
  const SellPage({super.key});
  @override
  State<SellPage> createState() => _SellPageState();
}

class _SellPageState extends State<SellPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _step = TextEditingController(text: '50');
  String _category = categories.first;
  int _hours = 24;
  bool _busy = false;

  @override
  void dispose() {
    for (final field in [_title, _description, _price, _step]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await context.read<Api>().sell(
        title: _title.text,
        description: _description.text,
        category: _category,
        startPrice: int.parse(_price.text),
        minStep: int.parse(_step.text),
        durationHours: _hours,
      );
      if (!mounted) return;
      showNote(context, 'Your item is up for bidding');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showNote(context, e.message);
    }
  }

  Widget _money(TextEditingController controller, String label) =>
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(7),
        ],
        decoration: InputDecoration(labelText: label, prefixText: '₹ '),
        validator: (v) =>
            (int.tryParse(v!) ?? 0) < 1 ? 'Enter an amount' : null,
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(title: const Text('Sell an item')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _title,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) =>
                  v!.trim().length < 3 ? 'At least 3 characters' : null,
            ),
            gap,
            TextFormField(
              controller: _description,
              maxLines: 3,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Condition and details',
              ),
            ),
            gap,
            Wrap(
              spacing: 8,
              children: [
                for (final category in categories)
                  ChoiceChip(
                    label: Text(category),
                    selected: _category == category,
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
            gap,
            _money(_price, 'Starting price'),
            gap,
            _money(_step, 'Smallest increase'),
            gap,
            Wrap(
              spacing: 8,
              children: [
                for (final (hours, label) in const [
                  (1, '1 hour'),
                  (24, '1 day'),
                  (72, '3 days'),
                  (168, '7 days'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _hours == hours,
                    onSelected: (_) => setState(() => _hours = hours),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: const Text('Start bidding'),
            ),
          ],
        ),
      ),
    );
  }
}
