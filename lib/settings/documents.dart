import 'dart:async';

import 'package:flutter/material.dart';

import '../core/ui.dart';
import 'product.dart';

void openTerms(BuildContext context) =>
    _openDocument(context, 'Terms of Use', Product.terms);

void openPrivacy(BuildContext context) =>
    _openDocument(context, 'Privacy Policy', Product.privacy);

void _openDocument(BuildContext context, String title, String text) {
  unawaited(
    push<void>(
      context,
      Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              SelectableText(
                text,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
              if (Product.supportEmail.isNotEmpty)
                const SelectableText('\nContact: ${Product.supportEmail}'),
            ],
          ),
        ),
      ),
    ),
  );
}
