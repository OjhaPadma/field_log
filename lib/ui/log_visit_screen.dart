import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';

extension OutcomeLabel on Outcome {
  String get label => switch (this) {
    Outcome.orderPlaced => 'Order placed',
    Outcome.noOrder => 'No order',
    Outcome.shopClosed => 'Shop closed',
    Outcome.followUp => 'Follow-up',
  };
}

class LogVisitScreen extends StatefulWidget {
  const LogVisitScreen({super.key, required this.onSave});
  final Future<void> Function(Visit) onSave;

  @override
  State<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends State<LogVisitScreen> {
  final form = GlobalKey<FormState>();
  String shop = '';
  String? note;
  Outcome? outcome;
  bool saving = false;
  bool failed = false;

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      saving = true;
      failed = false;
    });
    try {
      await widget.onSave(Visit(shopName: shop, outcome: outcome!, note: note));
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          failed = true;
        });
      }
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Log visit')),
      body: SafeArea(
        child: Form(
          key: form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                enabled: !saving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Shop name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a shop name'
                    : null,
                onSaved: (value) => shop = value!,
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<Outcome>(
                decoration: const InputDecoration(labelText: 'Outcome'),
                items: [
                  for (final option in Outcome.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
                onChanged: saving ? null : (value) => outcome = value,
                validator: (value) =>
                    value == null ? 'Choose an outcome' : null,
              ),
              const SizedBox(height: 20),
              TextFormField(
                enabled: !saving,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  alignLabelWithHint: true,
                ),
                maxLines: 4,
                onSaved: (value) => note = value,
              ),
              const SizedBox(height: 24),
              if (failed)
                Text(
                  'Could not save on this device. Try again.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                onPressed: saving ? null : save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(saving ? 'Saving…' : 'Save visit'),
              ),
              const SizedBox(height: 12),
              const Text(
                'Saves on this device, even offline.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
