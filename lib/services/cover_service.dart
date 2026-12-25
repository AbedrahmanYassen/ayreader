import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';
import '../features/library/models/book.dart';

class CoverService {
  CoverService._();

  static Directory? _cacheDir;
  static final Map<String, Future<File?>> _inFlight = {};
  static final Set<String> _noCover = {};

  static String _hashPath(String path) {
    var hash = 0x811c9dc5;
    for (final unit in path.toLowerCase().codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  static Future<Directory> _getCacheDir() async {
    if (_cacheDir != null) return _cacheDir!;
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'covers'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return _cacheDir = dir;
  }

  /// Returns a cached cover image [File] for [book], generating one from
  /// the first page (PDF) or embedded cover (EPUB/FB2) if needed.
  static Future<File?> getCover(Book book) {
    if (_noCover.contains(book.path)) return Future.value(null);
    return _inFlight.putIfAbsent(
      book.path,
      () => _resolveCover(book).whenComplete(() => _inFlight.remove(book.path)),
    );
  }

  static Future<void> preloadPdfCovers(Iterable<Book> books) async {
    for (final book in books) {
      if (book.format == 'pdf') {
        await getCover(book);
      }
    }
  }

  /// Waits for any in-flight cover extraction for [path] to finish and removes
  /// its cached cover image if present.
  static Future<void> releaseAndDeleteCache(String path) async {
    final pending = _inFlight[path];
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    _noCover.remove(path);
    try {
      final dir = await _getCacheDir();
      final cacheFile = File(p.join(dir.path, '${_hashPath(path)}.png'));
      if (cacheFile.existsSync()) {
        await cacheFile.delete();
      }
    } catch (_) {}
  }

  static Future<File?> _resolveCover(Book book) async {
    try {
      final source = File(book.path);
      if (!source.existsSync()) {
        _noCover.add(book.path);
        return null;
      }

      final dir = await _getCacheDir();
      final cacheFile = File(p.join(dir.path, '${_hashPath(book.path)}.png'));
      if (cacheFile.existsSync()) {
        if (cacheFile.lengthSync() > 0 &&
            await _isValidImage(await cacheFile.readAsBytes())) {
          return cacheFile;
        }
        debugPrint('Discarding invalid cached cover: ${cacheFile.path}');
        await cacheFile.delete();
      }

      Uint8List? bytes;
      switch (book.format) {
        case 'pdf':
          bytes = await _renderPdfFirstPage(book.path);
          break;
        case 'epub':
          bytes = await compute(_extractEpubCover, book.path);
          break;
        case 'fb2':
          bytes = await compute(_extractFb2Cover, book.path);
          break;
      }

      if (bytes == null || bytes.isEmpty) {
        if (book.format != 'pdf') _noCover.add(book.path);
        return null;
      }
      if (!await _isValidImage(bytes)) {
        debugPrint('Generated cover is not a decodable image: ${book.path}');
        if (book.format != 'pdf') _noCover.add(book.path);
        return null;
      }

      final temporary = File('${cacheFile.path}.tmp');
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(cacheFile.path);
      return cacheFile;
    } catch (error, stackTrace) {
      debugPrint('Failed to generate cover for ${book.path}: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (book.format != 'pdf') _noCover.add(book.path);
      return null;
    }
  }

  static Future<bool> _isValidImage(Uint8List bytes) async {
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(bytes);
      frame = await codec.getNextFrame();
      return frame.image.width > 0 && frame.image.height > 0;
    } catch (error) {
      debugPrint('Cover image validation failed: $error');
      return false;
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  static Future<Uint8List?> _renderPdfFirstPage(String path) async {
    PdfDocument? doc;
    PdfImage? pdfImage;
    ui.Image? uiImage;
    try {
      doc = await PdfDocument.openFile(path);
      if (doc.pages.isEmpty) return null;
      final page = await doc.pages.first.ensureLoaded();
      if (page.width <= 0 || page.height <= 0) return null;
      const targetWidth = 360;
      final targetHeight =
          (targetWidth * page.height / page.width).round().clamp(120, 900);

      pdfImage = await page.render(
        width: targetWidth,
        height: targetHeight,
        fullWidth: targetWidth.toDouble(),
        fullHeight: targetHeight.toDouble(),
      );
      if (pdfImage == null) {
        debugPrint('PDF cover render returned no image: $path');
        return null;
      }
      uiImage = await pdfImage.createImage();
      final data = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        debugPrint('PDF cover image could not be encoded: $path');
        return null;
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      uiImage?.dispose();
      pdfImage?.dispose();
      await doc?.dispose();
    }
  }
}

Uint8List? _extractEpubCover(String path) {
  try {
    final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());

    ArchiveFile? findEntry(String entryPath) {
      final norm = p.posix.normalize(entryPath);
      return zip.findFile(norm) ??
          zip.files.cast<ArchiveFile?>().firstWhere(
                (f) => f != null && f.name.toLowerCase() == norm.toLowerCase(),
                orElse: () => null,
              );
    }

    final container = findEntry('META-INF/container.xml');
    if (container != null) {
      final containerDoc = XmlDocument.parse(
          utf8.decode(container.content as List<int>, allowMalformed: true));
      final opfPath = containerDoc.descendants
          .whereType<XmlElement>()
          .firstWhere((e) => e.name.local == 'rootfile')
          .getAttribute('full-path');
      if (opfPath != null) {
        final opfEntry = findEntry(opfPath);
        if (opfEntry != null) {
          final opfDoc = XmlDocument.parse(
              utf8.decode(opfEntry.content as List<int>, allowMalformed: true));
          final items = opfDoc.descendants
              .whereType<XmlElement>()
              .where((e) => e.name.local == 'item')
              .toList();

          String? coverHref;
          // 1. EPUB3 properties="cover-image"
          for (final item in items) {
            final props = item.getAttribute('properties') ?? '';
            if (props.split(RegExp(r'\s+')).contains('cover-image')) {
              coverHref = item.getAttribute('href');
              break;
            }
          }
          // 2. EPUB2 <meta name="cover" content="item-id"/>
          if (coverHref == null) {
            String? coverId;
            for (final meta in opfDoc.descendants
                .whereType<XmlElement>()
                .where((e) => e.name.local == 'meta')) {
              if (meta.getAttribute('name') == 'cover') {
                coverId = meta.getAttribute('content');
                break;
              }
            }
            if (coverId != null) {
              for (final item in items) {
                if (item.getAttribute('id') == coverId) {
                  coverHref = item.getAttribute('href');
                  break;
                }
              }
            }
          }

          if (coverHref != null) {
            final full = p.posix
                .join(p.posix.dirname(opfPath), Uri.decodeFull(coverHref));
            final img = findEntry(full);
            if (img != null) {
              return Uint8List.fromList(img.content);
            }
          }
        }
      }
    }

    // Fallback: any image file in the archive with "cover" in its name.
    const imgExts = {'.jpg', '.jpeg', '.png', '.webp'};
    for (final f in zip.files) {
      if (!f.isFile) continue;
      final lower = f.name.toLowerCase();
      if (lower.contains('cover') && imgExts.any(lower.endsWith)) {
        return Uint8List.fromList(f.content as List<int>);
      }
    }
  } catch (_) {}
  return null;
}

Uint8List? _extractFb2Cover(String path) {
  try {
    final xmlStr =
        utf8.decode(File(path).readAsBytesSync(), allowMalformed: true);
    final doc = XmlDocument.parse(xmlStr);

    String? coverId;
    for (final cp in doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'coverpage')) {
      final img = cp.descendants
          .whereType<XmlElement>()
          .where((e) => e.name.local == 'image')
          .firstOrNull;
      if (img != null) {
        final href = img.attributes
            .where((a) => a.name.local == 'href')
            .firstOrNull
            ?.value;
        if (href != null && href.startsWith('#')) {
          coverId = href.substring(1);
          break;
        }
      }
    }

    final binaries = doc.descendants
        .whereType<XmlElement>()
        .where((e) => e.name.local == 'binary');
    XmlElement? target;
    if (coverId != null) {
      target =
          binaries.where((b) => b.getAttribute('id') == coverId).firstOrNull;
    }
    target ??= binaries.firstOrNull;
    if (target == null) return null;

    final cleaned = target.innerText.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return null;
    return base64Decode(cleaned);
  } catch (_) {
    return null;
  }
}
