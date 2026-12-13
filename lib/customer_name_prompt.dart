import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Asks for a customer's name in a small dialog. Returns the typed value
/// (empty means "remove the name"), or null when cancelled.
///
/// Lives at the top level so both the Customers list (long-press) and the
/// customer sheet (Rename button) use the same dialog.
Future<String?> promptCustomerName({
  required BuildContext context,
  required String number,
  String current = '',
}) async {
  final controller = TextEditingController(text: current);
  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Customer name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: number,
            helperText: 'Leave empty to show the number again',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  } finally {
    // Disposed only after the route is gone; doing it while the field still
    // paints threw "TextEditingController was used after being disposed".
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }
}
