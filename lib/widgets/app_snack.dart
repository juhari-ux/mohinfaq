import 'package:flutter/material.dart';

/// Snackbar berjaya atau ralat dengan ikon dan warna.
class AppSnack {
  AppSnack._();

  static void success(BuildContext context, String message) =>
      _show(context, message, Icons.check_circle_outline, isError: false);

  static void error(BuildContext context, String message) =>
      _show(context, message, Icons.error_outline, isError: true);

  static void _show(BuildContext context, String message, IconData icon,
      {required bool isError}) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isError ? scheme.errorContainer : scheme.primaryContainer;
    final fg = isError ? scheme.onErrorContainer : scheme.onPrimaryContainer;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: bg,
          content: Row(
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 12),
              Expanded(child: Text(message, style: TextStyle(color: fg))),
            ],
          ),
        ),
      );
  }
}
