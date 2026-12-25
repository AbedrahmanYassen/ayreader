import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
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
      state = StoreState(
        books: [for (final b in j['books']) Book(Map.from(b))],
        settings: Map<String, dynamic>.from(j['settings'] ?? const {}),
        collections: List<String>.from(j['collections'] ?? const []),
      );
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
    for (final path in paths) {
      final b = Book({'path': path});
      if (formats.contains(b.format) && known.add(path.toLowerCase())) {
        books.add(b);
      }
    }
    state = state.copyWith(books: books);
    save();
  }

  void removeBook(Book book) {
    state = state.copyWith(books: List<Book>.of(state.books)..remove(book));
    save();
  }

  void addCollection(String name) {
    if (name.isEmpty || state.collections.contains(name)) return;
    state = state.copyWith(
        collections: List<String>.of(state.collections)..add(name));
    save();
  }

  void setSetting(String key, dynamic value) {
    state = state.copyWith(
        settings: Map<String, dynamic>.of(state.settings)..[key] = value);
    save(notify: false);
  }

  Future<void> scan(String dirPath) async {
    try {
      final found = await Directory(dirPath)
          .list(recursive: true, followLinks: false)
          .handleError((_) {})
          .where((e) => e is File)
          .map((e) => e.path)
          .toList();
      add(found);
    } catch (_) {}
  }
}
