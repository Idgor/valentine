import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/ui.dart';
import '../lights/lights.dart';
import '../settings/product.dart';

class DeviceHeader extends StatelessWidget {
  const DeviceHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final (name, status, target, warning) = context
        .select<Lights, (String, LinkState, bool, String?)>(
          (l) => (l.name, l.status, l.hasTarget, l.storageError),
        );
    final error = status == LinkState.error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => openDevices(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      Product.appName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 8,
                        color: error
                            ? Colors.redAccent
                            : status == LinkState.online
                            ? mint
                            : muted,
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          warning ??
                              (target && status != LinkState.online
                                  ? status.label
                                  : name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: error || warning != null
                                ? Colors.redAccent
                                : muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 17, color: muted),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          IconButton.filledTonal(
            tooltip: 'My devices',
            onPressed: () => openDevices(context),
            style: IconButton.styleFrom(
              backgroundColor: panel,
              foregroundColor: accent,
              fixedSize: const Size.square(48),
            ),
            icon: const Icon(Icons.lightbulb_outline_rounded, size: 25),
          ),
        ],
      ),
    );
  }
}
