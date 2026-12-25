import 'package:flutter/material.dart';

import '../../core/ui.dart';

class EditingGuard<T> extends StatelessWidget {
  const EditingGuard({
    super.key,
    required this.child,
    required this.dirty,
    this.busy = false,
  });
  final Widget child;
  final bool dirty;
  final bool busy;

  @override
  Widget build(BuildContext context) => PopScope<T>(
    canPop: !dirty && !busy,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop || busy) return;
      final discard = await confirm(
        context,
        'Discard changes?',
        'Your unsaved changes will be lost.',
        action: 'Discard',
      );
      if (discard && context.mounted) Navigator.pop(context);
    },
    child: child,
  );
}
