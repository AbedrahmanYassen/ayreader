import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/dialogs.dart';
import '../../../../services/document_parser.dart';
import '../../library/providers/library_provider.dart';
import '../../library/models/book.dart';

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
  Future<Doc>? future;
  Doc? doc;
  late int current = book.pos;
  String query = '';

  String get theme => ref.read(storeProvider).settings['theme'] ?? 'Night';
  double get size =>
      (ref.read(storeProvider).settings['size'] ?? 19).toDouble();
  double get spacing =>
      (ref.read(storeProvider).settings['spacing'] ?? 1.6).toDouble();
  String get font => ref.read(storeProvider).settings['font'] ?? 'Georgia';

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
          duration: const Duration(milliseconds: 200));
    }
  }

  void mark(String text, {String note = '', bool quote = false}) {
    book.marks.add({
      'i': isPdf ? (current < 1 ? 1 : current) : current,
      't': text,
      'n': note,
      'q': quote
    });
    ref.read(storeProvider.notifier).save();
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(quote ? 'Quote saved' : 'Bookmark added')));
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

  void panel() => showDialog(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, refresh) => SimpleDialog(
              title: const Text('Contents, bookmarks and quotes'),
              children: [
                for (final m in book.marks)
                  ListTile(
                    leading: Icon(
                        m['q'] == true ? Icons.format_quote : Icons.bookmark),
                    title: Text(m['t'],
                        maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: (m['n'] as String).isEmpty ? null : Text(m['n']),
                    trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () {
                          refresh(() => book.marks.remove(m));
                          ref.read(storeProvider.notifier).save();
                          setState(() {});
                        }),
                    onTap: () {
                      Navigator.pop(c);
                      go(m['i']);
                    },
                  ),
                for (final e in doc?.toc ?? const <MapEntry<String, int>>[])
                  ListTile(
                      title: Text(e.key),
                      onTap: () {
                        Navigator.pop(c);
                        go(e.value);
                      }),
              ]),
        ),
      );

  void set(String key, Object value) {
    ref.read(storeProvider.notifier).setSetting(key, value);
    setState(() {});
  }

  TextSpan spans(String text, TextStyle style) {
    final colors = <String, Color>{
      for (final m in book.marks)
        if (m['q'] == true)
          (m['t'] as String).toLowerCase(): Colors.amber.withAlpha(90),
      if (query.isNotEmpty)
        query.toLowerCase(): Colors.deepOrange.withAlpha(150),
    };
    if (colors.isEmpty) return TextSpan(text: text, style: style);
    final re =
        RegExp(colors.keys.map(RegExp.escape).join('|'), caseSensitive: false);
    final out = <TextSpan>[];
    text.splitMapJoin(re, onMatch: (m) {
      out.add(TextSpan(
          text: m[0],
          style: TextStyle(backgroundColor: colors[m[0]!.toLowerCase()])));
      return '';
    }, onNonMatch: (s) {
      out.add(TextSpan(text: s));
      return '';
    });
    return TextSpan(style: style, children: out);
  }

  Widget textView(Doc d) {
    final style = TextStyle(
        color: readerThemes[theme]!.$2,
        fontSize: size,
        height: spacing,
        fontFamily: font);
    return ScrollablePositionedList.builder(
      itemScrollController: scroll,
      scrollOffsetController: offset,
      itemPositionsListener: positions,
      initialScrollIndex: book.pos.clamp(0, d.paragraphs.length - 1),
      itemCount: d.paragraphs.length,
      itemBuilder: (_, i) => Center(
        child: Container(
          width: 760,
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
          child: SelectableText.rich(
            spans(d.paragraphs[i], style),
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
                            final note =
                                await askText(context, 'Note (optional)');
                            if (note == null || !mounted) return;
                            current = i;
                            mark(selected, note: note, quote: true);
                            setState(() {});
                          }),
                  ]);
            },
          ),
        ),
      ),
    );
  }

  Widget pdfView() {
    final view = PdfViewer.file(
      book.path,
      controller: pdf,
      initialPageNumber: book.pos < 1 ? 1 : book.pos,
      params: PdfViewerParams(onPageChanged: (n) {
        if (n != null && pdf.isReady) track(n, n / pdf.pageCount);
      }),
    );
    // The same widget tree for both modes, so switching theme keeps the page.
    return ColorFiltered(
      colorFilter: theme == 'Night'
          ? const ColorFilter.matrix([
              -1,
              0,
              0,
              0,
              255,
              0,
              -1,
              0,
              0,
              255,
              0,
              0,
              -1,
              0,
              255,
              0,
              0,
              0,
              1,
              0
            ])
          : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
      child: view,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(storeProvider);
    final compact = MediaQuery.sizeOf(context).width < 800;
    final appBarActions = compact
        ? <Widget>[
            if (!isPdf)
              IconButton(
                tooltip: 'Find in book',
                icon: const Icon(Icons.search),
                onPressed: () async {
                  final value = await askText(context, 'Find in book');
                  if (value == null) return;
                  setState(() => query = value);
                  find(1);
                },
              ),
            PopupMenuButton<String>(
              tooltip: 'Reader settings',
              icon: const Icon(Icons.more_vert),
              onSelected: (v) {
                if (v == 'theme') return;
                if (v == 'smaller') {
                  set('size', (size - 1).clamp(12, 40));
                }
                if (v == 'larger') {
                  set('size', (size + 1).clamp(12, 40));
                }
                if (v == 'spacing') {
                  set('spacing', spacing >= 2 ? 1.2 : spacing + .2);
                }
              },
              itemBuilder: (_) => [
                for (final t in isPdf ? ['Day', 'Night'] : readerThemes.keys)
                  PopupMenuItem(
                      value: 'theme-$t',
                      onTap: () => set('theme', t),
                      child: Text('$t theme')),
                if (!isPdf) ...[
                  const PopupMenuItem(
                      value: 'smaller', child: Text('Smaller text')),
                  const PopupMenuItem(
                      value: 'larger', child: Text('Larger text')),
                  const PopupMenuItem(
                      value: 'spacing', child: Text('Change line spacing')),
                ],
              ],
            ),
            IconButton(
                tooltip: 'Add bookmark',
                onPressed: bookmark,
                icon: const Icon(Icons.bookmark_add)),
            IconButton(
                tooltip: 'Contents and bookmarks',
                onPressed: panel,
                icon: const Icon(Icons.toc)),
          ]
        : <Widget>[
            if (!isPdf) ...[
              SizedBox(
                  width: 180,
                  child: TextField(
                      decoration:
                          const InputDecoration(hintText: 'Find in book'),
                      onChanged: (v) => setState(() => query = v),
                      onSubmitted: (_) => find(1))),
              IconButton(
                  tooltip: 'Previous match',
                  onPressed: () => find(-1),
                  icon: const Icon(Icons.arrow_upward)),
              IconButton(
                  tooltip: 'Next match',
                  onPressed: () => find(1),
                  icon: const Icon(Icons.arrow_downward)),
              IconButton(
                  tooltip: 'Smaller text',
                  onPressed: () => set('size', (size - 1).clamp(12, 40)),
                  icon: const Icon(Icons.text_decrease)),
              IconButton(
                  tooltip: 'Larger text',
                  onPressed: () => set('size', (size + 1).clamp(12, 40)),
                  icon: const Icon(Icons.text_increase)),
              IconButton(
                  tooltip: 'Line spacing',
                  onPressed: () =>
                      set('spacing', spacing >= 2 ? 1.2 : spacing + .2),
                  icon: const Icon(Icons.format_line_spacing)),
              PopupMenuButton<String>(
                  tooltip: 'Font',
                  icon: const Icon(Icons.font_download),
                  onSelected: (v) => set('font', v),
                  itemBuilder: (_) => [
                        for (final f in [
                          'Georgia',
                          'Segoe UI',
                          'Times New Roman',
                          'Consolas'
                        ])
                          PopupMenuItem(value: f, child: Text(f))
                      ]),
            ],
            PopupMenuButton<String>(
                tooltip: 'Colors',
                icon: const Icon(Icons.palette),
                onSelected: (v) => set('theme', v),
                itemBuilder: (_) => [
                      for (final t
                          in isPdf ? ['Day', 'Night'] : readerThemes.keys)
                        PopupMenuItem(value: t, child: Text(t))
                    ]),
            IconButton(
                tooltip: 'Add bookmark',
                onPressed: bookmark,
                icon: const Icon(Icons.bookmark_add)),
            IconButton(
                tooltip: 'Contents and bookmarks',
                onPressed: panel,
                icon: const Icon(Icons.toc)),
          ];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
        for (final k in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.pageDown
        ])
          SingleActivator(k): () => page(1),
        for (final k in [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.pageUp
        ])
          SingleActivator(k): () => page(-1),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: readerThemes[theme]!.$1,
          appBar: AppBar(title: Text(book.title), actions: appBarActions),
          body: isPdf
              ? pdfView()
              : FutureBuilder<Doc>(
                  future: future,
                  builder: (_, s) {
                    if (s.hasError) {
                      return Center(
                          child: Text('Could not open this book: ${s.error}',
                              style:
                                  TextStyle(color: readerThemes[theme]!.$2)));
                    }
                    if (!s.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return textView(doc = s.data!);
                  }),
          bottomNavigationBar:
              LinearProgressIndicator(value: book.progress, minHeight: 5),
        ),
      ),
    );
  }
}
