import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:html/parser.dart' as html;
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

class Doc {
  final paragraphs = <String>[];
  final toc = <MapEntry<String, int>>[];
}

String _decode(List<int> b) {
  if (b.length > 1 &&
      ((b[0] == 0xff && b[1] == 0xfe) || (b[0] == 0xfe && b[1] == 0xff))) {
    final le = b[0] == 0xff;
    return String.fromCharCodes([
      for (var i = 2; i + 1 < b.length; i += 2)
        le ? b[i] | b[i + 1] << 8 : b[i] << 8 | b[i + 1]
    ]);
  }
  try {
    return utf8.decode(b);
  } catch (_) {
    return latin1.decode(b);
  }
}

List<String> _blocks(String markup) {
  final s = markup
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'<(title|head)>.*?</head>', caseSensitive: false), '')
      .replaceAll(
          RegExp(r'</(p|div|h\d|li|tr|v|subtitle|w:p)>|<br\s*/?>',
              caseSensitive: false),
          '\n');
  final text = html.parseFragment(s).text ?? '';
  return [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim()
  ];
}

Doc loadDoc(String path) {
  final doc = Doc();
  final bytes = File(path).readAsBytesSync();
  final ext = p.extension(path).toLowerCase();
  void chapter(List<String> lines) {
    if (lines.isEmpty) return;
    final t = lines.first;
    doc.toc.add(MapEntry(
        t.length > 70 ? '${t.substring(0, 70)}…' : t, doc.paragraphs.length));
    doc.paragraphs.addAll(lines);
  }

  if (ext == '.epub' || ext == '.docx') {
    final zip = ZipDecoder().decodeBytes(bytes);
    String read(String name) {
      final f = zip.findFile(name);
      if (f == null) throw FormatException('Missing $name in book');
      return _decode(f.content as List<int>);
    }

    if (ext == '.docx') {
      doc.paragraphs.addAll(_blocks(read('word/document.xml')));
    } else {
      Iterable<XmlElement> tags(String xml, String name) =>
          XmlDocument.parse(xml)
              .descendants
              .whereType<XmlElement>()
              .where((e) => e.name.local == name);
      final opf = tags(read('META-INF/container.xml'), 'rootfile')
          .first
          .getAttribute('full-path')!;
      final package = read(opf);
      final items = {
        for (final i in tags(package, 'item'))
          i.getAttribute('id'): i.getAttribute('href')
      };
      for (final ref in tags(package, 'itemref')) {
        final href = items[ref.getAttribute('idref')];
        if (href == null) continue;
        chapter(_blocks(read(p.posix.normalize(
            p.posix.join(p.posix.dirname(opf), Uri.decodeFull(href))))));
      }
    }
  } else if (ext == '.fb2') {
    final xml = _decode(bytes).replaceAll(
        RegExp(r'<(description|binary)[\s>].*?</\1>', dotAll: true), '');
    for (final section in xml.split(RegExp(r'<section[^>]*>'))) {
      chapter(_blocks(section));
    }
  } else {
    doc.paragraphs.addAll(_decode(bytes)
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty));
  }
  if (doc.paragraphs.isEmpty) {
    throw const FormatException('No readable text found');
  }
  return doc;
}
