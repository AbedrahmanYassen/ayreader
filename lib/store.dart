import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const formats = ['epub', 'pdf', 'fb2', 'txt', 'docx'];

class Book {
  Book(this.data);
  final Map<String, dynamic> data;
  String get path => data['path'];
  String get title => p.basenameWithoutExtension(path);
  String get format => p.extension(path).replaceFirst('.', '').toLowerCase();
  bool flag(String k) => data[k] == true;
  int get pos => data['pos'] ?? 0;
  double get progress => (data['progress'] ?? 0).toDouble();
  int get opened => data['opened'] ?? 0;
  List get marks => data['marks'] ??= [];
  List get collections => data['collections'] ??= [];
}

class Store extends ChangeNotifier {
  late File _file;
  List<Book> books = [];
  Map<String, dynamic> settings = {};
  List<String> collections = [];

  Future<void> load() async {
    final dir = await getApplicationSupportDirectory();
    _file = File(p.join(dir.path, 'library.json'));
    if (!_file.existsSync()) return;
    try {
      final j = jsonDecode(_file.readAsStringSync());
      books = [for (final b in j['books']) Book(Map.from(b))];
      settings = Map.from(j['settings']);
      collections = List<String>.from(j['collections']);
    } catch (_) {
      _file.copySync('${_file.path}.broken');
    }
  }

  void save({bool notify = true}) {
    final tmp = File('${_file.path}.tmp');
    tmp.writeAsStringSync(jsonEncode({
      'books': [for (final b in books) b.data],
      'settings': settings,
      'collections': collections,
    }));
    tmp.renameSync(_file.path);
    if (notify) notifyListeners();
  }

  void add(Iterable<String> paths) {
    final known = {for (final b in books) b.path.toLowerCase()};
    for (final path in paths) {
      final b = Book({'path': path});
      if (formats.contains(b.format) && known.add(path.toLowerCase())) books.add(b);
    }
    save();
  }
}
