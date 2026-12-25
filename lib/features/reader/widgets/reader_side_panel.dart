import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class ReaderSidePanel extends StatelessWidget {
  const ReaderSidePanel({
    required this.spec,
    required this.toc,
    required this.marks,
    required this.onJump,
    required this.onDeleteMark,
    required this.onClose,
    super.key,
  });

  final ReaderThemeSpec spec;
  final List<MapEntry<String, int>> toc;
  final List marks;
  final ValueChanged<int> onJump;
  final ValueChanged<dynamic> onDeleteMark;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Material(
        color: spec.chromeBg,
        elevation: 16,
        shadowColor: Colors.black.withAlpha(110),
        child: Container(
          width: 340,
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: spec.border)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Text(
                      'Book Companion',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: spec.fg,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close_rounded,
                          size: 20, color: spec.fg.withAlpha(180)),
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
              TabBar(
                labelColor: spec.accent,
                unselectedLabelColor: spec.fg.withAlpha(150),
                indicatorColor: spec.accent,
                dividerColor: spec.border,
                tabs: [
                  Tab(text: 'Contents (${toc.length})'),
                  Tab(text: 'Notes (${marks.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    // Contents Tab
                    toc.isEmpty
                        ? _EmptyTab(
                            icon: Icons.toc_rounded,
                            message: 'No table of contents available.',
                            spec: spec,
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: toc.length,
                            separatorBuilder: (_, __) =>
                                Divider(height: 1, color: spec.border),
                            itemBuilder: (_, i) {
                              final entry = toc[i];
                              return ListTile(
                                dense: true,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                title: Text(
                                  entry.key,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: spec.fg,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: spec.fg.withAlpha(110),
                                ),
                                onTap: () => onJump(entry.value),
                              );
                            },
                          ),
                    // Bookmarks & Quotes Tab
                    marks.isEmpty
                        ? _EmptyTab(
                            icon: Icons.bookmarks_outlined,
                            message:
                                'Select text to save a quote, or tap bookmark.',
                            spec: spec,
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: marks.length,
                            itemBuilder: (_, i) {
                              final m = marks[i];
                              final isQuote = m['q'] == true;
                              final note = (m['n'] as String?) ?? '';
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: spec.bg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: spec.border),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => onJump(m['i'] as int),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              isQuote
                                                  ? Icons.format_quote_rounded
                                                  : Icons.bookmark_rounded,
                                              size: 16,
                                              color: spec.accent,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              isQuote ? 'Quote' : 'Bookmark',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: spec.accent,
                                              ),
                                            ),
                                            const Spacer(),
                                            InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              onTap: () => onDeleteMark(m),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 16,
                                                  color: spec.fg.withAlpha(140),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: isQuote
                                              ? const EdgeInsets.only(left: 10)
                                              : EdgeInsets.zero,
                                          decoration: isQuote
                                              ? BoxDecoration(
                                                  border: Border(
                                                    left: BorderSide(
                                                      color: spec.accent,
                                                      width: 2.5,
                                                    ),
                                                  ),
                                                )
                                              : null,
                                          child: Text(
                                            m['t'] as String,
                                            maxLines: 4,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: spec.fg,
                                            ),
                                          ),
                                        ),
                                        if (note.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            note,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontStyle: FontStyle.italic,
                                              color: spec.fg.withAlpha(170),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTab extends StatelessWidget {
  const _EmptyTab({
    required this.icon,
    required this.message,
    required this.spec,
  });

  final IconData icon;
  final String message;
  final ReaderThemeSpec spec;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: spec.fg.withAlpha(110)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: spec.fg.withAlpha(150),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
