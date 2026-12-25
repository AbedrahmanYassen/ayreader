import 'package:path/path.dart' as p;
import '../../../core/utils/title_extractor.dart';

class Book {
  Book(this.data);

  final Map<String, dynamic> data;

  String get path => data['path'] as String;
  String get rawTitle => p.basenameWithoutExtension(path);
  String get title {
    final custom = (data['customTitle'] as String?)?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    return extractSmartTitle(path);
  }

  String get format => p.extension(path).replaceFirst('.', '').toLowerCase();
  bool flag(String key) => data[key] == true;
  int get pos => data['pos'] ?? 0;
  double get progress => (data['progress'] ?? 0).toDouble();
  int get opened => data['opened'] ?? 0;
  List get marks => data['marks'] ??= [];
  List get collections => data['collections'] ??= [];
}
