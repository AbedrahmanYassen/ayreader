import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../../core/dialogs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/document_parser.dart';
import '../../library/models/book.dart';
import '../../library/providers/library_provider.dart';
import '../widgets/reader_appearance_popover.dart';
import '../widgets/reader_side_panel.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({required this.book, super.key});

  final Book book;
  @override
  ConsumerState<ReaderScreen> createState() => _ReaderState();
}

class _ReaderState extends ConsumerState<ReaderScreen> {
  Book get book => widget.book;
  bool get isPdf => book.format == 'pdf';
  final scroll = ItemScrollController();
  final offset = ScrollOffsetController();
  final positions = ItemPositionsListener.create();
  final pdf = PdfViewerController();
  final findController = TextEditingController();

  Future<Doc>? future;
  Doc? doc;
  late int current = book.pos;
  String query = '';

  bool _showFind = false;
  bool _showAppearance = false;
  bool _showSidePanel = false;
  bool _zenMode = false;

  String get theme => ref.read(storeProvider).settings['theme'] ?? 'Midnight';
  double get size =>
      (ref.read(storeProvider).settings['size'] ?? 19).toDouble();
  double get spacing =>
      (ref.read(storeProvider).settings['spacing'] ?? 1.6).toDouble();
  String get font => ref.read(storeProvider).settings['font'] ?? 'Georgia';
  double get columnWidth =>
      (ref.read(storeProvider).settings['columnWidth'] ?? 740).toDouble();

  @override
  void initState() {
    super.initState();
    if (!isPdf) future = compute(loadDoc, book.path);
    positions.itemPositions.addListener(() {
      final visible =
          positions.itemPositions.value.where((e) => e.itemTrailingEdge > 0);
      if (visible.isEmpty || doc == null) return;
      final first = visible.map((e) => e.index).reduce((a, b) => a < b ? a : b);
      final atEnd = visible.any((e) =>
          e.index == doc!.paragraphs.length - 1 && e.itemTrailingEdge <= 1.05);
      if (first != current || (atEnd && book.progress < 1)) {
        track(first, atEnd ? 1 : first / doc!.paragraphs.length);
      }
    });
  }

  @override
  void dispose() {
    findController.dispose();
    super.dispose();
  }

  void track(int pos, double progress) {
    current = pos;
    book.data['pos'] = pos;
    book.data['progress'] = progress;
    ref.read(storeProvider.notifier).save(notify: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void go(int i) {
    if (isPdf) {
      if (pdf.isReady) pdf.goToPage(pageNumber: i);
    } else if (scroll.isAttached) {
      scroll.jumpTo(index: i);
    }
  }

  void page(int dir) {
    if (isPdf) {
      if (pdf.isReady) {
        go(((pdf.pageNumber ?? 1) + dir).clamp(1, pdf.pageCount));
      }
    } else if (scroll.isAttached) {
      offset.animateScroll(
        offset: dir * MediaQuery.sizeOf(context).height * .75,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void mark(String text, {String note = '', bool quote = false}) {
    book.marks.add({
      'i': isPdf ? (current < 1 ? 1 : current) : current,
      't': text,
      'n': note,
      'q': quote,
    });
    ref.read(storeProvider.notifier).save();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(quote ? 'Quote saved' : 'Bookmark added')),
    );
  }

  void bookmark() => mark(isPdf
      ? 'Page ${current < 1 ? 1 : current}'
      : doc?.paragraphs[current] ?? '');

  void find(int dir) {
    final list = doc?.paragraphs;
    if (list == null || query.isEmpty) return;
    for (var step = 1; step <= list.length; step++) {
      final i = (current + dir * step) % list.length;
      if (list[i].toLowerCase().contains(query.toLowerCase())) return go(i);
    }
  }

  void setSetting(String key, Object value) {
    ref.read(storeProvider.notifier).setSetting(key, value);
    setState(() {});
  }

  TextSpan spans(String text, TextStyle style, ReaderThemeSpec spec) {
    final colors = <String, Color>{
      for (final m in book.marks)
        if (m['q'] == true)
          (m['t'] as String).toLowerCase(): spec.accent.withAlpha(70),
      if (query.isNotEmpty)
        query.toLowerCase(): Colors.deepOrange.withAlpha(150),
    };
    if (colors.isEmpty) return TextSpan(text: text, style: style);
    final re =
        RegExp(colors.keys.map(RegExp.escape).join('|'), caseSensitive: false);
    final out = <TextSpan>[];
    text.splitMapJoin(
      re,
      onMatch: (m) {
        out.add(TextSpan(
          text: m[0],
          style: TextStyle(backgroundColor: colors[m[0]!.toLowerCase()]),
        ));
        return '';
      },
      onNonMatch: (s) {
        out.add(TextSpan(text: s));
        return '';
      },
    );
    return TextSpan(style: style, children: out);
  }

  Widget textView(Doc d, ReaderThemeSpec spec) {
    final style = TextStyle(
      color: spec.fg,
      fontSize: size,
      height: spacing,
      fontFamily: font,
    );
    return ScrollablePositionedList.builder(
      padding: const EdgeInsets.symmetric(vertical: 36),
      itemScrollController: scroll,
      scrollOffsetController: offset,
      itemPositionsListener: positions,
      initialScrollIndex: book.pos.clamp(0, d.paragraphs.length - 1),
      itemCount: d.paragraphs.length,
      itemBuilder: (_, i) => Center(
        child: Container(
          width: columnWidth,
          padding: const EdgeInsets.fromLTRB(28, 7, 28, 7),
          child: SelectableText.rich(
            spans(d.paragraphs[i], style, spec),
            contextMenuBuilder: (_, state) {
              final value = state.textEditingValue;
              final selected = value.selection.textInside(value.text);
              return AdaptiveTextSelectionToolbar.buttonItems(
                anchors: state.contextMenuAnchors,
                buttonItems: [
                  ...state.contextMenuButtonItems,
                  if (selected.isNotEmpty)
                    ContextMenuButtonItem(
                      label: 'Save quote',
                      onPressed: () async {
                        state.hideToolbar();
                        final note = await askText(
                          context,
                          'Add a note (optional)',
                          hintText: 'Your thoughts on this passage...',
                        );
                        if (note == null || !mounted) return;
                        current = i;
                        mark(selected, note: note, quote: true);
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget pdfView(ReaderThemeSpec spec) {
    final view = PdfViewer.file(
      book.path,
      controller: pdf,
      initialPageNumber: book.pos < 1 ? 1 : book.pos,
      params: PdfViewerParams(
        onPageChanged: (n) {
          if (n != null && pdf.isReady) track(n, n / pdf.pageCount);
        },
      ),
    );
    return ColorFiltered(
      colorFilter: spec.isDark
          ? const ColorFilter.matrix([
              -1, 0, 0, 0, 255,
              0, -1, 0, 0, 255,
              0, 0, -1, 0, 255,
              0, 0, 0, 1, 0,
            ])
          : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
      child: view,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(storeProvider);
    final spec = resolveReaderTheme(theme);
    final pct = (book.progress * 100).round().clamp(0, 100);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_showAppearance || _showSidePanel || _showFind) {
            setState(() {
              _showAppearance = false;
              _showSidePanel = false;
              _showFind = false;
            });
          } else if (_zenMode) {
            setState(() => _zenMode = false);
          } else {
            Navigator.pop(context);
          }
        },
        if (!isPdf)
          const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
              setState(() {
                _showFind = !_showFind;
                _showAppearance = false;
              }),
        for (final k in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.pageDown,
        ])
          SingleActivator(k): () => page(1),
        for (final k in [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.pageUp,
        ])
          SingleActivator(k): () => page(-1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: spec.bg,
          appBar: _zenMode
              ? null
              : AppBar(
                  backgroundColor: spec.chromeBg,
                  foregroundColor: spec.fg,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  shape: Border(bottom: BorderSide(color: spec.border)),
                  leading: IconButton(
                    tooltip: 'Back to library (Esc)',
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          book.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: spec.fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: spec.accent.withAlpha(30),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$pct%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: spec.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    if (!isPdf)
                      IconButton(
                        tooltip: 'Find in book (Ctrl+F)',
                        icon: Icon(
                          Icons.search_rounded,
                          color: _showFind ? spec.accent : spec.fg,
                        ),
                        onPressed: () => setState(() {
                          _showFind = !_showFind;
                          _showAppearance = false;
                        }),
                      ),
                    IconButton(
                      tooltip: 'Add bookmark',
                      icon: const Icon(Icons.bookmark_add_outlined),
                      onPressed: bookmark,
                    ),
                    IconButton(
                      tooltip: 'Typography & Theme',
                      icon: Icon(
                        Icons.text_format_rounded,
                        color: _showAppearance ? spec.accent : spec.fg,
                      ),
                      onPressed: () => setState(() {
                        _showAppearance = !_showAppearance;
                        _showFind = false;
                      }),
                    ),
                    IconButton(
                      tooltip: 'Contents & Notes',
                      icon: Icon(
                        Icons.menu_book_rounded,
                        color: _showSidePanel ? spec.accent : spec.fg,
                      ),
                      onPressed: () => setState(() {
                        _showSidePanel = !_showSidePanel;
                        _showAppearance = false;
                      }),
                    ),
                    IconButton(
                      tooltip: 'Focus mode',
                      icon: const Icon(Icons.fullscreen_rounded),
                      onPressed: () => setState(() {
                        _zenMode = true;
                        _showAppearance = false;
                        _showSidePanel = false;
                        _showFind = false;
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
          body: Stack(
            children: [
              // Main Reading Surface
              Positioned.fill(
                child: isPdf
                    ? pdfView(spec)
                    : FutureBuilder<Doc>(
                        future: future,
                        builder: (_, s) {
                          if (s.hasError) {
                            return Center(
                              child: Text(
                                'Could not open this book: ${s.error}',
                                style: TextStyle(color: spec.fg),
                              ),
                            );
                          }
                          if (!s.hasData) {
                            return Center(
                              child: CircularProgressIndicator(
                                color: spec.accent,
                              ),
                            );
                          }
                          return textView(doc = s.data!, spec);
                        },
                      ),
              ),
              // Floating Find Bar
              if (_showFind && !isPdf && !_zenMode)
                Positioned(
                  top: 12,
                  right: 20,
                  child: Material(
                    color: spec.chromeBg,
                    elevation: 10,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: spec.border),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 210,
                            child: TextField(
                              controller: findController,
                              autofocus: true,
                              style: TextStyle(fontSize: 13.5, color: spec.fg),
                              decoration: InputDecoration(
                                hintText: 'Find in book...',
                                hintStyle: TextStyle(
                                    color: spec.fg.withAlpha(130)),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 8),
                              ),
                              onChanged: (v) => setState(() => query = v),
                              onSubmitted: (_) => find(1),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Previous match',
                            icon: Icon(Icons.keyboard_arrow_up_rounded,
                                color: spec.fg),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => find(-1),
                          ),
                          IconButton(
                            tooltip: 'Next match',
                            icon: Icon(Icons.keyboard_arrow_down_rounded,
                                color: spec.fg),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => find(1),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            icon: Icon(Icons.close_rounded,
                                size: 18, color: spec.fg.withAlpha(160)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() {
                              _showFind = false;
                              query = '';
                              findController.clear();
                            }),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Floating Appearance Popover
              if (_showAppearance && !_zenMode)
                Positioned(
                  top: 12,
                  right: 20,
                  child: ReaderAppearancePanel(
                    isPdf: isPdf,
                    currentThemeKey: spec.name,
                    font: font,
                    fontSize: size,
                    lineSpacing: spacing,
                    columnWidth: columnWidth,
                    onThemeChanged: (v) => setSetting('theme', v),
                    onFontChanged: (v) => setSetting('font', v),
                    onSizeChanged: (v) => setSetting('size', v),
                    onSpacingChanged: (v) => setSetting('spacing', v),
                    onWidthChanged: (v) => setSetting('columnWidth', v),
                  ),
                ),
              // Slide-over Side Panel
              if (_showSidePanel && !_zenMode)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: ReaderSidePanel(
                    spec: spec,
                    toc: doc?.toc ?? const <MapEntry<String, int>>[],
                    marks: book.marks,
                    onJump: (idx) {
                      setState(() => _showSidePanel = false);
                      go(idx);
                    },
                    onDeleteMark: (m) {
                      book.marks.remove(m);
                      ref.read(storeProvider.notifier).save();
                      setState(() {});
                    },
                    onClose: () => setState(() => _showSidePanel = false),
                  ),
                ),
              // Floating Exit Focus Mode Pill
              if (_zenMode)
                Positioned(
                  top: 16,
                  right: 16,
                  child: Material(
                    color: spec.chromeBg.withAlpha(220),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: spec.border),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setState(() => _zenMode = false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fullscreen_exit_rounded,
                                size: 16, color: spec.fg),
                            const SizedBox(width: 6),
                            Text(
                              'Exit Focus',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: spec.fg,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          bottomNavigationBar: _zenMode
              ? null
              : Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: spec.chromeBg,
                    border: Border(top: BorderSide(color: spec.border)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous page',
                        icon: Icon(Icons.chevron_left_rounded,
                            size: 20, color: spec.fg),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => page(-1),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: book.progress.clamp(0.0, 1.0),
                            minHeight: 4,
                            backgroundColor: spec.border,
                            valueColor: AlwaysStoppedAnimation(spec.accent),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isPdf && pdf.isReady
                            ? 'Page ${pdf.pageNumber ?? 1} of ${pdf.pageCount} · $pct%'
                            : '$pct% read',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: spec.fg.withAlpha(180),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Next page',
                        icon: Icon(Icons.chevron_right_rounded,
                            size: 20, color: spec.fg),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => page(1),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
