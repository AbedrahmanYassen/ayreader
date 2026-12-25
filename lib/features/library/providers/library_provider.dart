import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../services/cover_service.dart';
import '../models/book.dart';
import '../models/store_state.dart';

const formats = ['epub', 'pdf', 'fb2', 'txt', 'docx'];

final storeProvider = NotifierProvider<Store, StoreState>(Store.new);

class Store extends Notifier<StoreState> {
  late File _file;

  @override
  StoreState build() => const StoreState();

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File(p.join(dir.path, 'library.json'));
    if (!_file.existsSync()) return;
    try {
      final j = jsonDecode(_file.readAsStringSync());
      final loadedBooks = [
        for (final b in j['books'])
          if (!_isIgnoredPath(b['path'] as String? ?? '')) Book(Map.from(b))
      ];
      state = StoreState(
        books: loadedBooks,
        settings: Map<String, dynamic>.from(j['settings'] ?? const {}),
        collections: List<String>.from(j['collections'] ?? const []),
      );
      if (loadedBooks.length != (j['books'] as List).length) {
        save(notify: false);
      }
      unawaited(CoverService.preloadPdfCovers(loadedBooks));
    } catch (_) {
      _file.copySync('${_file.path}.broken');
    }
  }

  void save({bool notify = true}) {
    final tmp = File('${_file.path}.tmp');
    tmp.writeAsStringSync(jsonEncode({
      'books': [for (final b in state.books) b.data],
      'settings': state.settings,
      'collections': state.collections,
    }));
    tmp.renameSync(_file.path);
    if (notify) state = state.copyWith();
  }

  void add(Iterable<String> paths) {
    final known = {for (final b in state.books) b.path.toLowerCase()};
    final books = List<Book>.of(state.books);
    final addedBooks = <Book>[];
    for (final path in paths) {
      if (_isIgnoredPath(path)) continue;
      final b = Book({'path': path});
      if (formats.contains(b.format) && known.add(path.toLowerCase())) {
        books.add(b);
        addedBooks.add(b);
      }
    }
    state = state.copyWith(books: books);
    save();
    unawaited(CoverService.preloadPdfCovers(addedBooks));
  }

  void removeBook(Book book) {
    state = state.copyWith(books: List<Book>.of(state.books)..remove(book));
    save();
  }

  Future<({int deleted, List<String> failed})> deleteBooksFromDevice(
    Iterable<Book> booksToDelete,
  ) async {
    final targets = booksToDelete.toList();
    if (targets.isEmpty) return (deleted: 0, failed: <String>[]);

    final removed = <Book>{};
    final failed = <String>[];

    for (final book in targets) {
      try {
        await CoverService.releaseAndDeleteCache(book.path);
        final file = File(book.path);
        if (file.existsSync()) {
          try {
            await file.delete();
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 150));
            await file.delete();
          }
        }
        removed.add(book);
      } catch (_) {
        failed.add(book.title);
      }
    }

    if (removed.isNotEmpty) {
      state = state.copyWith(
        books: state.books.where((b) => !removed.contains(b)).toList(),
      );
      save();
    }

    return (deleted: removed.length, failed: failed);
  }

  void addCollection(String name) {
    if (name.isEmpty || state.collections.contains(name)) return;
    state = state.copyWith(
        collections: List<String>.of(state.collections)..add(name));
    save();
  }

  void setSetting(String key, dynamic value, {bool notify = false}) {
    state = state.copyWith(
        settings: Map<String, dynamic>.of(state.settings)..[key] = value);
    save(notify: notify);
  }

  static const _ignoredSegments = {
    r'$recycle.bin',
    'system volume information',
    'windows',
    'program files',
    'program files (x86)',
    'programdata',
    'appdata',
    'node_modules',
    'site-packages',
    'mpl-data',
    '.git',
    '.venv',
    '.dart_tool',
    '.pub-cache',
    '.gradle',
  };

  bool _isIgnoredPath(String filePath) {
    final lower = filePath.toLowerCase();
    for (final seg in _ignoredSegments) {
      if (lower.contains('\\$seg\\') || lower.contains('/$seg/')) return true;
    }
    return false;
  }

  Future<void> scan(String dirPath) async {
    try {
      final found = await Directory(dirPath)
          .list(recursive: true, followLinks: false)
          .handleError((_) {})
          .where((e) => e is File && !_isIgnoredPath(e.path))
          .map((e) => e.path)
          .toList();
      add(found);
    } catch (_) {}
  }
}
