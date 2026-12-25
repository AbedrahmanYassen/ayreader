import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../models/book.dart';
import 'book_cover.dart';

class ContinueReadingBanner extends StatelessWidget {
  const ContinueReadingBanner({
    required this.book,
    required this.onResume,
    super.key,
  });

  final Book book;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final pct = (book.progress * 100).round().clamp(0, 100);

    return Container(
      margin: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.surfaceElevated,
            p.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 100,
            child: BookCover(book: book, compact: true),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'CONTINUE READING',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: p.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: book.progress.clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: p.border,
                          valueColor: AlwaysStoppedAnimation(p.accent),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$pct% complete',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          FilledButton.icon(
            onPressed: onResume,
            icon: const Icon(Icons.menu_book_rounded, size: 18),
            label: const Text('Resume'),
          ),
        ],
      ),
    );
  }
}
