import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import '../../../services/cover_service.dart';
import '../models/book.dart';

class _CoverPalette {
  const _CoverPalette(this.base, this.accent, this.ink);
  final Color base;
  final Color accent;
  final Color ink;
}

const _palettes = [
  _CoverPalette(Color(0xFF2C3E50), Color(0xFFE3A857), Color(0xFFF6F2EA)),
  _CoverPalette(Color(0xFF5C2B29), Color(0xFFE8B49A), Color(0xFFFAF3EE)),
  _CoverPalette(Color(0xFF234237), Color(0xFFA7D4B4), Color(0xFFF2F7F3)),
  _CoverPalette(Color(0xFF3E2F4C), Color(0xFFD5B4E8), Color(0xFFF7F2FA)),
  _CoverPalette(Color(0xFF6B4423), Color(0xFFF0C987), Color(0xFFFCF6EC)),
  _CoverPalette(Color(0xFF1F3A4B), Color(0xFF8CC4DE), Color(0xFFF0F7FA)),
  _CoverPalette(Color(0xFF4B3832), Color(0xFFDEC19B), Color(0xFFFAF4EC)),
  _CoverPalette(Color(0xFF2E353B), Color(0xFFB5C4D1), Color(0xFFF2F5F8)),
];

class BookCover extends StatefulWidget {
  const BookCover({
    required this.book,
    this.compact = false,
    super.key,
  });

  final Book book;
  final bool compact;

  @override
  State<BookCover> createState() => _BookCoverState();
}

class _BookCoverState extends State<BookCover> {
  Future<File?>? _coverFuture;

  @override
  void initState() {
    super.initState();
    _initCover();
  }

  @override
  void didUpdateWidget(covariant BookCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.path != widget.book.path) {
      _initCover();
    }
  }

  void _initCover() {
    if (widget.book.format != 'pdf') {
      _coverFuture = CoverService.getCover(widget.book);
    } else {
      _coverFuture = null;
    }
  }

  _CoverPalette get _palette {
    final hash = widget.book.title.codeUnits
        .fold<int>(0, (h, c) => (h * 31 + c) & 0x7fffffff);
    return _palettes[hash % _palettes.length];
  }

  String get _initial {
    final t = widget.book.title.trim();
    return t.isEmpty ? 'B' : t[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final pal = _palette;
    final compact = widget.compact;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(65),
            blurRadius: compact ? 8 : 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: widget.book.format == 'pdf'
          ? _pdfFirstPageCover(pal, compact)
          : FutureBuilder<File?>(
              future: _coverFuture,
              builder: (context, snap) {
                final file = snap.data;
                if (file != null) {
                  return _imageOverlay(
                    compact,
                    Image.file(
                      file,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          _proceduralCover(pal, compact),
                    ),
                  );
                }
                return _proceduralCover(pal, compact);
              },
            ),
    );
  }

  Widget _pdfFirstPageCover(_CoverPalette pal, bool compact) {
    return PdfDocumentViewBuilder.file(
      widget.book.path,
      builder: (context, document) {
        if (document == null || document.pages.isEmpty) {
          return _proceduralCover(pal, compact);
        }
        return _imageOverlay(
          compact,
          ColoredBox(
            color: Colors.white,
            child: PdfPageView(
              document: document,
              pageNumber: 1,
              alignment: Alignment.center,
            ),
          ),
        );
      },
    );
  }

  Widget _imageOverlay(bool compact, Widget child) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: compact ? 6 : 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withAlpha(85),
                  Colors.white.withAlpha(25),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: compact ? 6 : 10,
          bottom: compact ? 6 : 10,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 5 : 7,
              vertical: compact ? 2 : 3,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(165),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white.withAlpha(45)),
            ),
            child: Text(
              widget.book.format.toUpperCase(),
              style: TextStyle(
                fontSize: compact ? 8.5 : 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _proceduralCover(_CoverPalette pal, bool compact) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            pal.base,
            Color.lerp(pal.base, Colors.black, 0.28)!,
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: compact ? -6 : -10,
            bottom: compact ? -12 : -18,
            child: Text(
              _initial,
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: compact ? 64 : 112,
                fontWeight: FontWeight.w700,
                height: 1,
                color: pal.accent.withAlpha(22),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: compact ? 7 : 11,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withAlpha(75),
                    Colors.white.withAlpha(20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: compact ? 14 : 20,
            right: compact ? 10 : 16,
            top: compact ? 10 : 16,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: pal.accent.withAlpha(180),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              compact ? 18 : 28,
              compact ? 10 : 16,
              compact ? 10 : 14,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact)
                  Text(
                    widget.book.title,
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 15,
                      height: 1.28,
                      fontWeight: FontWeight.w600,
                      color: pal.ink,
                      letterSpacing: 0.1,
                    ),
                  )
                else
                  Center(
                    child: Text(
                      _initial,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: pal.ink,
                      ),
                    ),
                  ),
                const Spacer(),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 5 : 7,
                    vertical: compact ? 2 : 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(70),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: pal.accent.withAlpha(80)),
                  ),
                  child: Text(
                    widget.book.format.toUpperCase(),
                    style: TextStyle(
                      fontSize: compact ? 9 : 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: pal.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
