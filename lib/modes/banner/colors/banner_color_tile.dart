import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/ui.dart';
import 'rgb_sheet.dart';

class BannerColorTile extends StatefulWidget {
  const BannerColorTile({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  State<BannerColorTile> createState() => _BannerColorTileState();
}

class _BannerColorTileState extends State<BannerColorTile> {
  static int _nextId = 0;
  StreamSubscription<Color>? _changes;
  bool _opening = false;

  @override
  void dispose() {
    _changes?.cancel();
    _changes = null;
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    FocusManager.instance.primaryFocus?.unfocus();
    var last = widget.color;
    void apply(Color color) {
      if (!mounted || color == last) return;
      last = color;
      widget.onChanged(color);
    }

    try {
      final Color? result;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final id = ++_nextId;
        _changes = pickerChanges(id).listen(apply);
        result = await pickColor(
          context,
          widget.color,
          alpha: true,
          pickerId: id,
        );
      } else {
        result = await showRgbSheet(context, widget.label, widget.color);
      }
      if (result != null) apply(result);
    } finally {
      _changes?.cancel();
      _changes = null;
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      minTileHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      title: Text(widget.label, style: Theme.of(context).textTheme.titleMedium),
      onTap: _open,
      trailing: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24, width: 4),
        ),
      ),
    ),
  );
}
