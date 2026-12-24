import 'package:flutter/material.dart';

/// A newer source selection cancels pending navigation, not a file import.
class AuraNavigation {
  int _selection = 0;

  void cancelPending() => _selection++;

  bool _visible(BuildContext context) =>
      context.mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      Visibility.of(context);

  int? select(BuildContext context) => _visible(context) ? ++_selection : null;

  bool isCurrent(BuildContext context, int selection) =>
      selection == _selection && _visible(context);
}
