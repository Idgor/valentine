import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../core/ui.dart';
import 'banner_settings.dart';

class BannerHistoryScreen extends StatefulWidget {
  const BannerHistoryScreen(this.history, {super.key});
  final BannerHistory history;

  @override
  State<BannerHistoryScreen> createState() => _BannerHistoryScreenState();
}

class _BannerHistoryScreenState extends State<BannerHistoryScreen> {
  late final _entries = widget.history.read();
  bool _clearing = false;

  Future<void> _clear() async {
    if (_clearing) return;
    _clearing = true;
    try {
      await widget.history.clear();
      if (mounted) setState(_entries.clear);
    } catch (_) {
      if (mounted) {
        notice(context, 'Could not clear history. Please try again.');
      }
    } finally {
      _clearing = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 44,
      title: const Text('History'),
      actions: [
        IconButton(
          tooltip: 'Clear history',
          icon: const Icon(
            CupertinoIcons.trash,
            color: Colors.redAccent,
            size: 22,
          ),
          onPressed: _clear,
        ),
      ],
    ),
    body: SafeArea(
      child: _entries.isEmpty
          ? const _EmptyHistory()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _entries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _entries[index];
                return Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    minTileHeight: 56,
                    onTap: () => Navigator.pop(context, item),
                    title: Text(
                      item.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                );
              },
            ),
    ),
  );
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 146,
            height: 65,
            child: FittedBox(
              child: Text(
                '[LED]',
                style: TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 2
                    ..color = const Color(0xFFC479FF),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Create first banner',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Create a banner to see it here',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 16),
          ),
        ],
      ),
    ),
  );
}
