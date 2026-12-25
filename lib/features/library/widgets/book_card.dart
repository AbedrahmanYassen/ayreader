import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../models/book.dart';
import 'book_cover.dart';

class BookCard extends StatefulWidget {
  const BookCard({
    required this.book,
    required this.onOpen,
    required this.menuBuilder,
    this.onDelete,
    this.isSelected = false,
    this.selectionMode = false,
    this.onToggleSelect,
    super.key,
  });

  final Book book;
  final VoidCallback onOpen;
  final WidgetBuilder menuBuilder;
  final VoidCallback? onDelete;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback? onToggleSelect;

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

    final showCheckbox = widget.onToggleSelect != null &&
        (widget.selectionMode || widget.isSelected || _hovered);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: widget.isSelected
              ? p.accentSoft
              : (_hovered ? p.surfaceElevated : p.surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.isSelected
                ? p.accent
                : (_hovered ? p.accent.withAlpha(150) : p.border),
            width: widget.isSelected ? 2 : 1,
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
          onTap: widget.selectionMode
              ? () => widget.onToggleSelect?.call()
              : widget.onOpen,
          onLongPress: widget.onToggleSelect,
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
                      if (showCheckbox)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: _SelectionBadge(
                            selected: widget.isSelected,
                            onTap: widget.onToggleSelect!,
                          ),
                        ),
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
                        if (!widget.selectionMode) ...[
                          if (widget.onDelete != null)
                            _DeleteIconButton(onPressed: widget.onDelete!),
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: widget.menuBuilder(context),
                          ),
                        ],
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
    this.onDelete,
    this.isSelected = false,
    this.selectionMode = false,
    this.onToggleSelect,
    super.key,
  });

  final Book book;
  final VoidCallback onOpen;
  final WidgetBuilder menuBuilder;
  final VoidCallback? onDelete;
  final bool isSelected;
  final bool selectionMode;
  final VoidCallback? onToggleSelect;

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
    final showCheckbox = widget.onToggleSelect != null &&
        (widget.selectionMode || widget.isSelected || _hovered);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: widget.isSelected
              ? p.accentSoft
              : (_hovered ? p.surfaceElevated : p.surface),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: widget.isSelected
                ? p.accent
                : (_hovered ? p.accent.withAlpha(140) : p.border),
            width: widget.isSelected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: widget.selectionMode
              ? () => widget.onToggleSelect?.call()
              : widget.onOpen,
          onLongPress: widget.onToggleSelect,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                if (showCheckbox) ...[
                  _SelectionBadge(
                    selected: widget.isSelected,
                    onTap: widget.onToggleSelect!,
                  ),
                  const SizedBox(width: 12),
                ],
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
                if (!widget.selectionMode) ...[
                  if (widget.onDelete != null)
                    _DeleteIconButton(onPressed: widget.onDelete!),
                  widget.menuBuilder(context),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteIconButton extends StatefulWidget {
  const _DeleteIconButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_DeleteIconButton> createState() => _DeleteIconButtonState();
}

class _DeleteIconButtonState extends State<_DeleteIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    return Tooltip(
      message: 'Delete from device',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _hovered ? errorColor.withAlpha(24) : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.delete_outline_rounded,
              size: 16,
              color: _hovered ? errorColor : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: selected ? p.accent : Colors.black.withAlpha(150),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? p.accent : Colors.white.withAlpha(200),
            width: 1.5,
          ),
        ),
        child: selected
            ? Icon(Icons.check_rounded, size: 16, color: p.onAccent)
            : null,
      ),
    );
  }
}
