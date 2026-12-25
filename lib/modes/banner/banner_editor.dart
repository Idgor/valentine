import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/storage.dart';
import '../../core/ui.dart';
import 'banner_controls.dart';
import 'banner_display.dart';
import 'banner_history_screen.dart';
import 'banner_input.dart';
import 'banner_presentation.dart';
import 'banner_settings.dart';

class BannerEditor extends StatefulWidget {
  const BannerEditor({super.key});

  @override
  State<BannerEditor> createState() => _BannerEditorState();
}

class _BannerEditorState extends State<BannerEditor> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _history = BannerHistory(context.read<Storage>());
  BannerSettings _item = const BannerSettings();
  bool _starting = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _apply(BannerSettings item) => setState(() => _item = item);

  Future<void> _restore() async {
    if (_starting) return;
    _focus.unfocus();
    final saved = await push<BannerSettings>(
      context,
      BannerHistoryScreen(_history),
    );
    if (!mounted || saved == null) return;
    _text.value = TextEditingValue(
      text: saved.text,
      selection: TextSelection.collapsed(offset: saved.text.length),
    );
    _apply(saved);
  }

  Future<void> _start() async {
    if (_starting) return;
    if (_item.empty) {
      _focus.requestFocus();
      return;
    }
    _focus.unfocus();
    final snapshot = _item;
    _starting = true;
    try {
      var saved = true;
      try {
        await _history.add(snapshot);
      } catch (_) {
        saved = false;
      }
      if (!mounted ||
          ModalRoute.isCurrentOf(context) != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      if (!saved) notice(context, 'Could not save banner to history.');
      await push<void>(context, BannerPresentation(snapshot));
    } finally {
      _starting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = BannerLayout(context, _item);
    final height = MediaQuery.sizeOf(context).shortestSide >= 600 ? 56.0 : 48.0;
    final inset = height + 32;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        title: const Text('Create LED Banner'),
        actions: [
          IconButton(
            tooltip: 'History',
            onPressed: _restore,
            icon: const Icon(CupertinoIcons.clock, size: 22),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, inset),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BannerInput(
                    layout: layout,
                    controller: _text,
                    focus: _focus,
                    bottomInset: inset,
                    onChanged: (text) => _apply(_item.copyWith(text: text)),
                  ),
                  const SizedBox(height: 12),
                  BannerControls(layout: layout, onChanged: _apply),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              height: height,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _start,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Start LED Banner'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
