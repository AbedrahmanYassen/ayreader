import 'package:path/path.dart' as p;

const _minorWords = {
  'a',
  'an',
  'the',
  'and',
  'but',
  'or',
  'for',
  'nor',
  'on',
  'at',
  'to',
  'from',
  'by',
  'of',
  'in',
  'with',
  'as',
  'vs',
  'via',
};

final _noiseTagRe = RegExp(
  r'[\(\[]\s*(?:pdfdrive|z-lib(?:\.org)?|zlib|libgen|epub|pdf|fb2|docx|txt|retail|final|v\d+|edition|\d+(?:st|nd|rd|th)\s+ed(?:ition)?|\d{4}|gnv\d+|o.?reilly)\s*[\)\]]',
  caseSensitive: false,
);

final _bracketYearOrSiteRe = RegExp(
  r'[\(\[][^\)\]]*(?:pdfdrive|z-lib|zlib|libgen|\.org|\.com|\.net)[^\)\]]*[\)\]]',
  caseSensitive: false,
);

final _trailingNoiseRe = RegExp(
  r'(?:[_\s-]+(?:v\d+|final|retail|compressed|copy|scan|ocr))+$',
  caseSensitive: false,
);

final _leadingIndexRe = RegExp(r'^\d{1,3}\s*[-_.\)]\s+(?=[A-Za-z])');

/// Extracts a clean, human-readable book title from a raw file path.
String extractSmartTitle(String filePath) {
  final rawStem = p.basenameWithoutExtension(filePath).trim();
  if (rawStem.isEmpty) return rawStem;

  var s = rawStem;

  // Remove noisy bracketed/parenthesized tags (site names, formats, years).
  s = s.replaceAll(_bracketYearOrSiteRe, ' ');
  s = s.replaceAll(_noiseTagRe, ' ');

  // Remove leading publisher tags like "[O'Reilly] "
  s = s.replaceFirst(RegExp(r'^\[[^\]]{2,30}\]\s*'), '');

  // Remove trailing version/release suffixes.
  s = s.replaceAll(_trailingNoiseRe, '');

  // Replace underscores and pluses with spaces.
  s = s.replaceAll(RegExp(r'[_+]+'), ' ');

  // If the name uses dots as word separators (e.g. "Clean.Code.2008"), convert them.
  final dotCount = '.'.allMatches(s).length;
  if (dotCount >= 2 || (dotCount == 1 && !s.contains(' '))) {
    s = s.replaceAll('.', ' ');
  }

  // Split camelCase / PascalCase boundaries (e.g. "GeorgeOrwell" -> "George Orwell").
  s = s.replaceAllMapped(
    RegExp(r'([a-z])([A-Z])'),
    (m) => '${m[1]} ${m[2]}',
  );

  // Normalize dashes surrounded by spaces or multiple dashes.
  s = s.replaceAll(RegExp(r'\s*--+\s*'), ' - ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();

  // Remove leading track/chapter numbers like "01 - Dune".
  s = s.replaceFirst(_leadingIndexRe, '');

  // Trim stray punctuation at the edges.
  s = s.replaceAll(RegExp(r'^[\s\-_,.;:]+|[\s\-_,.;:]+$'), '');

  if (s.isEmpty) return rawStem;

  // Apply smart title casing.
  final words = s.split(' ');
  final titled = <String>[];
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (w.isEmpty) continue;
    final isEdge = i == 0 || i == words.length - 1;
    final afterSeparator = i > 0 && (words[i - 1] == '-' || words[i - 1].endsWith(':'));

    // Preserve short all-caps acronyms (e.g. AI, SQL, API, UX).
    if (w.length >= 2 && w.length <= 5 && w == w.toUpperCase() && RegExp(r'^[A-Z]+$').hasMatch(w)) {
      titled.add(w);
      continue;
    }

    // Handle hyphenated words like "data-intensive".
    if (w.contains('-') && w.length > 1) {
      titled.add(w.split('-').map((part) => _capitalize(part)).join('-'));
      continue;
    }

    final lower = w.toLowerCase();
    if (!isEdge && !afterSeparator && _minorWords.contains(lower)) {
      titled.add(lower);
    } else {
      titled.add(_capitalize(lower));
    }
  }

  final result = titled.join(' ').trim();
  return result.isEmpty ? rawStem : result;
}

String _capitalize(String word) {
  if (word.isEmpty) return word;
  return word[0].toUpperCase() + word.substring(1);
}
