import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

extension ContextExtensions on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get textTheme => Theme.of(this).textTheme;

  void showMessage(String message) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<T?> push<T>(Widget screen) =>
      Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => screen));
}

extension ArabicDigits on int {
  /// This number written with Eastern Arabic digits.
  String get arabicDigits => '$this'.replaceAllMapped(
    RegExp(r'\d'),
    (digit) => String.fromCharCode(0x0660 + int.parse(digit[0]!)),
  );
}
