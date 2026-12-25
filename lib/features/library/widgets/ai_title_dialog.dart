import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/ai_title_service.dart';
import '../models/book.dart';
import '../providers/library_provider.dart';

class AiTitleDialog extends ConsumerStatefulWidget {
  const AiTitleDialog({super.key});

  @override
  ConsumerState<AiTitleDialog> createState() => _AiTitleDialogState();
}

class _AiTitleDialogState extends ConsumerState<AiTitleDialog> {
  bool _checking = true;
  bool _hasNativeLib = false;
  bool _hasModel = false;
  String _aiDirPath = '';

  bool _downloading = false;
  double _downloadProgress = 0;
  String _downloadLabel = '';

  bool _enhancing = false;
  bool _cancelled = false;
  String _statusText = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final lib = await AiTitleService.findServerBinary();
    final model = await AiTitleService.isModelDownloaded();
    final dir = await AiTitleService.getAiDir();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _hasNativeLib = lib != null;
      _hasModel = model;
      _aiDirPath = dir.path;
    });
  }

  Future<void> _downloadEngine() async {
    setState(() {
      _downloading = true;
      _downloadProgress = 0;
      _downloadLabel = 'Preparing engine download...';
      _error = null;
    });
    try {
      await AiTitleService.downloadNativeEngine(
        onProgress: (progress, status) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = progress;
            _downloadLabel = status;
          });
        },
      );
      final lib = await AiTitleService.findServerBinary();
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _hasNativeLib = lib != null;
        if (!_hasNativeLib) {
          _error = 'Downloaded archive did not contain ${AiTitleService.serverFileName}.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Engine download failed: $e';
      });
    }
  }

  Future<void> _downloadModel() async {
    setState(() {
      _downloading = true;
      _downloadProgress = 0;
      _downloadLabel = 'Starting download...';
      _error = null;
    });
    try {
      await AiTitleService.downloadModel(
        onProgress: (progress, receivedMb, totalMb) {
          if (!mounted) return;
          setState(() {
            _downloadProgress = progress;
            _downloadLabel = totalMb > 0
                ? '$receivedMb MB / $totalMb MB'
                : '$receivedMb MB downloaded';
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _hasModel = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Download failed: $e';
      });
    }
  }

  Future<void> _runEnhancer({required bool onlyMissing}) async {
    final store = ref.read(storeProvider);
    final targets = store.books.where((b) {
      if (!onlyMissing) return true;
      final custom = (b.data['customTitle'] as String?)?.trim() ?? '';
      return custom.isEmpty;
    }).toList();

    if (targets.isEmpty) {
      setState(() => _statusText = 'All books already have AI-enhanced titles.');
      return;
    }

    setState(() {
      _enhancing = true;
      _cancelled = false;
      _error = null;
      _statusText = 'Loading local model...';
    });

    try {
      await AiTitleService.enhanceTitles(
        books: targets,
        isCancelled: () => _cancelled,
        onProgress: (index, total, book) {
          if (!mounted) return;
          setState(() {
            _statusText = 'Analyzing $index / $total: ${book.rawTitle}';
          });
        },
        onBookRenamed: (Book book, String newTitle) {
          book.data['customTitle'] = newTitle;
          ref.read(storeProvider.notifier).save();
        },
      );
      if (!mounted) return;
      setState(() {
        _enhancing = false;
        _statusText = _cancelled
            ? 'Stopped early. Completed titles were saved.'
            : 'Done! Enhanced ${targets.length} book titles.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enhancing = false;
        _error = 'Inference failed: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: p.accent, size: 22),
          const SizedBox(width: 10),
          const Text(
            'AI Title Enhancer (Local)',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: _checking
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Uses a small local Qwen2.5-0.5B GGUF model via llama.cpp FFI '
                    'to infer clean book titles from each file’s name and opening pages. '
                    'Runs 100% offline.',
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  _StatusRow(
                    label: 'Local AI Engine (${AiTitleService.serverFileName})',
                    ok: _hasNativeLib,
                    palette: p,
                  ),
                  const SizedBox(height: 8),
                  _StatusRow(
                    label: 'Local Model (Qwen2.5-0.5B, ~400 MB)',
                    ok: _hasModel,
                    palette: p,
                  ),
                  if (!_hasNativeLib && !_downloading) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.border),
                      ),
                      child: SelectableText(
                        'Click "Download Engine" below to install ${AiTitleService.serverFileName} '
                        'automatically into:\n$_aiDirPath',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                    ),
                  ],
                  if (_downloading) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: _downloadProgress),
                    const SizedBox(height: 6),
                    Text(
                      _downloadLabel,
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                  ],
                  if (_enhancing || _statusText.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    if (_enhancing) const LinearProgressIndicator(),
                    if (_enhancing) const SizedBox(height: 8),
                    Text(
                      _statusText,
                      style: TextStyle(fontSize: 12.5, color: p.textPrimary),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFFFF6B78)),
                    ),
                  ],
                ],
              ),
      ),
      actions: [
        if (_enhancing)
          TextButton(
            onPressed: () => setState(() => _cancelled = true),
            child: const Text('Stop'),
          )
        else ...[
          TextButton(
            onPressed: _downloading ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (!_hasNativeLib && !_downloading)
            FilledButton.icon(
              onPressed: _downloadEngine,
              icon: const Icon(Icons.downloading_rounded, size: 18),
              label: const Text('Download Engine'),
            ),
          if (_hasNativeLib && !_hasModel && !_downloading)
            FilledButton.icon(
              onPressed: _downloadModel,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download Model'),
            ),
          if (_hasModel && _hasNativeLib && !_downloading)
            FilledButton.icon(
              onPressed: () => _runEnhancer(onlyMissing: true),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Enhance Titles'),
            ),
        ],
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.ok,
    required this.palette,
  });

  final String label;
  final bool ok;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 18,
          color: ok ? const Color(0xFF66D19E) : palette.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: palette.textPrimary),
          ),
        ),
      ],
    );
  }
}
