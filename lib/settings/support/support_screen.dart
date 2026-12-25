import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import 'support_request.dart';

void openSupport(BuildContext context) =>
    push<void>(context, const SupportScreen());

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final form = GlobalKey<FormState>();
  final fields = ['Manufacturer', 'Device model', 'Comment'];
  final values = List.filled(3, '');
  bool consent = false;
  bool busy = false;
  Future<void> _submit() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    final request = SupportRequest(values[0], values[1], values[2]);
    setState(() => busy = true);
    try {
      final sent = await request.send(
        consent: consent,
        lamps: context.read<Lights>().devices.values,
      );
      if (mounted && sent) {
        notice(context, 'Message sent. Thank you!');
        Navigator.pop(context);
      }
    } on FormatException catch (e) {
      if (mounted) notice(context, e.message);
    } on PlatformException catch (e) {
      if (mounted) {
        notice(
          context,
          e.message ?? 'Could not send your message. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Write to support')),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (var i = 0; i < fields.length; i++) ...[
              TextFormField(
                decoration: InputDecoration(
                  labelText: fields[i],
                  alignLabelWithHint: true,
                ),
                maxLines: i == 2 ? 5 : 1,
                textInputAction: i == 2
                    ? TextInputAction.newline
                    : TextInputAction.next,
                validator: (text) =>
                    text == null || text.trim().isEmpty ? 'Required' : null,
                onSaved: (text) => values[i] = text!.trim(),
              ),
              const SizedBox(height: 14),
            ],
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Include diagnostics'),
              subtitle: const Text(
                'Share iOS version, light names, connection types and status with support.',
              ),
              value: consent,
              onChanged: (v) => setState(() => consent = v ?? false),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: const Text('Send'),
            ),
          ],
        ),
      ),
    ),
  );
}
