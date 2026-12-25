import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../catalog/light_mode.dart';
import '../catalog/mode_store.dart';
import '../editor/mode_cover.dart';
import '../editor/mode_editor.dart';

class ModeTile extends StatelessWidget {
  const ModeTile({
    super.key,
    required this.mode,
    required this.manage,
    required this.selected,
    required this.select,
  });
  final LightMode mode;
  final bool manage;
  final bool selected;
  final VoidCallback select;

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
      context,
      'Delete ${mode.name}?',
      'This custom mode will be permanently deleted.',
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<Modes>().delete(mode);
    } catch (_) {
      if (context.mounted) {
        notice(context, 'Could not delete mode. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 146,
      child: Semantics(
        selected: selected,
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: selected
                ? const BorderSide(color: accent, width: 3)
                : BorderSide.none,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ModeCover(
                colors: mode.colors,
                asset: mode.asset,
                cover: mode.cover,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xF5080910)],
                    stops: [0.25, 1],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 14,
                right: 12,
                child: Text(
                  mode.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    height: 1.1,
                  ),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(onTap: select),
              ),
              if (selected)
                const Positioned(
                  left: 11,
                  top: 11,
                  child: IgnorePointer(
                    child: CircleAvatar(
                      radius: 15,
                      backgroundColor: accent,
                      child: Icon(Icons.check_rounded, color: canvas),
                    ),
                  ),
                ),
              if (mode.custom && manage)
                Positioned(
                  top: 2,
                  right: 2,
                  child: PopupMenuButton<String>(
                    tooltip: 'Mode options',
                    icon: const CircleAvatar(
                      radius: 15,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.more_horiz, color: Colors.white),
                    ),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit mode')),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                    onSelected: (action) {
                      if (action == 'edit') {
                        editMode(context, mode);
                      } else {
                        _delete(context);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
