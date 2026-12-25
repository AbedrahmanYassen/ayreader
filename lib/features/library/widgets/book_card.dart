import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../models/book.dart';
import 'book_cover.dart';

class BookCard extends StatefulWidget {
  const BookCard({
    required this.book,
    required this.onOpen,
    required this.menuBuilder,
    super.key,
  });

  final Book book;
  final VoidCallback onOpen;
  final WidgetBuilder menuBuilder;

  @override
  State<BookCard> createState() => _BookCardState();
}

class _BookCardState extends State<BookCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final b = widget.book;
    final pct = (b.progress * 100).round().clamp(0, 100);
    final isFav = b.flag('fav');
    final isRead = b.flag('read');

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: _hovered ? p.surfaceElevated : p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered ? p.accent.withAlpha(150) : p.border,
            width: 1,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: Colors.black.withAlpha(45),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : [],
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      BookCover(book: b),
                      if (isFav || isRead)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(140),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isFav ? Icons.favorite : Icons.check_circle,
                              size: 13,
                              color: isFav
                                  ? const Color(0xFFFF6B78)
                                  : const Color(0xFF66D19E),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 6, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: widget.menuBuilder(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: b.progress.clamp(0.0, 1.0),
                              minHeight: 4,
                              backgroundColor: p.border,
                              valueColor: AlwaysStoppedAnimation(p.accent),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          pct > 0 ? '$pct%' : 'New',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: pct > 0 ? p.textSecondary : p.accent,
                          ),
                        ),
                      ],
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

class BookListTile extends StatefulWidget {
  const BookListTile({
    required this.book,
    required this.onOpen,
    required this.menuBuilder,
    super.key,
  });

  final Book book;
  final VoidCallback onOpen;
  final WidgetBuilder menuBuilder;

  @override
  State<BookListTile> createState() => _BookListTileState();
}

class _BookListTileState extends State<BookListTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final b = widget.book;
    final pct = (b.progress * 100).round().clamp(0, 100);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: _hovered ? p.surfaceElevated : p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hovered ? p.accent.withAlpha(140) : p.border,
          ),
        ),
        child: InkWell(
          onTap: widget.onOpen,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 60,
                  child: BookCover(book: b, compact: true),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            b.format.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                            ),
                          ),
                          if (b.flag('fav')) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.favorite,
                                size: 13, color: Color(0xFFFF6B78)),
                          ],
                          if (b.collections.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              b.collections.join(' · '),
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 110,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        pct > 0 ? '$pct% read' : 'Unread',
                        style: TextStyle(
                          fontSize: 12,
                          color: p.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: b.progress.clamp(0.0, 1.0),
                          minHeight: 4,
                          backgroundColor: p.border,
                          valueColor: AlwaysStoppedAnimation(p.accent),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                widget.menuBuilder(context),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
