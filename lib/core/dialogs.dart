import 'package:flutter/material.dart';

Future<String?> askText(BuildContext context, String title) {
  var value = '';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        autofocus: true,
        onChanged: (text) => value = text,
        onSubmitted: (text) => Navigator.pop(dialogContext, text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, value),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
