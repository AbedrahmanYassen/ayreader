import 'package:flutter/material.dart';

Future<String?> askText(
  BuildContext context,
  String title, {
  String? hintText,
  String? initialValue,
  String confirmLabel = 'Save',
}) {
  final controller = TextEditingController(text: initialValue);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: hintText),
          onSubmitted: (text) => Navigator.pop(dialogContext, text),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

Future<bool> confirmDeleteFromDevice(
  BuildContext context, {
  required List<String> titles,
  String? singleFilePath,
}) async {
  if (titles.isEmpty) return false;
  final isSingle = titles.length == 1;
  final previewTitles = titles.take(5).toList();
  final remaining = titles.length - previewTitles.length;
  final errorColor = Theme.of(context).colorScheme.error;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        isSingle
            ? 'Delete "${titles.first}" from device?'
            : 'Delete ${titles.length} files from device?',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will permanently delete the file(s) from your device and remove them from your library.',
            ),
            if (isSingle && singleFilePath != null) ...[
              const SizedBox(height: 10),
              Text(
                singleFilePath,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(dialogContext).textTheme.bodySmall?.color,
                ),
              ),
            ] else if (!isSingle) ...[
              const SizedBox(height: 10),
              for (final title in previewTitles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '• $title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              if (remaining > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'and $remaining more...',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(dialogContext).textTheme.bodySmall?.color,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: errorColor,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(isSingle ? 'Delete' : 'Delete ${titles.length}'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
