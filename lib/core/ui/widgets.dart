import 'package:flutter/material.dart';
import '../theme.dart';

class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      ?trailing,
    ],
  );
}

class InfoPanel extends StatelessWidget {
  const InfoPanel(
    this.title,
    this.description,
    this.icon, {
    super.key,
    this.action,
  });
  final String title;
  final String description;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: accent.withValues(alpha: 0.12),
          child: Icon(icon, size: 36, color: accent),
        ),
        const SizedBox(height: 20),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.4, color: muted),
        ),
        if (action != null) ...[const SizedBox(height: 22), action!],
      ],
    ),
  );
}
