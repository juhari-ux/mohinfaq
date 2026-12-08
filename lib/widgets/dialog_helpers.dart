import 'package:flutter/material.dart';

/// showDialog selesai sebaik dialog di-pop, tetapi medan teksnya masih
/// dilukis semasa animasi tutup. Melupuskan controller serta-merta
/// menyebabkan ralat '_dependents.isEmpty', jadi tunggu animasi selesai.
void disposeAfterClose(List<TextEditingController> ctrls) {
  Future<void>.delayed(const Duration(milliseconds: 500), () {
    for (final c in ctrls) {
      c.dispose();
    }
  });
}

/// Dialog pengesahan; pulang true bila pengguna sahkan.
Future<bool> confirmDialog(BuildContext context,
    {required String title,
    required String body,
    required String action,
    bool destructive = true}) async {
  final scheme = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: destructive
          ? Icon(Icons.warning_amber_rounded, color: scheme.error)
          : null,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}
