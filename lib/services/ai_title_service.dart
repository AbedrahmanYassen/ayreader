import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import '../features/library/models/book.dart';
import 'document_parser.dart';

class AiTitleService {
  AiTitleService._();

  static const modelFileName = 'qwen2.5-0.5b-instruct-q4_k_m.gguf';
  static const modelUrl =
      'https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_k_m.gguf';

  static String get serverFileName =>
      Platform.isWindows ? 'llama-server.exe' : 'llama-server';

  static Future<Directory> getAiDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'ai'));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static Future<File> getModelFile() async {
    final dir = await getAiDir();
    return File(p.join(dir.path, modelFileName));
  }

  /// Searches next to the executable (for packaged installers) and in AppSupport/ai.
  static Future<File?> findServerBinary() async {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    final besideExe = File(p.join(exeDir, serverFileName));
    if (besideExe.existsSync()) return besideExe;

    final aiDir = await getAiDir();
    final inAiDir = File(p.join(aiDir.path, serverFileName));
    if (inAiDir.existsSync()) return inAiDir;

    return null;
  }

  static Future<bool> isModelDownloaded() async {
    final f = await getModelFile();
    return f.existsSync() && f.lengthSync() > 1024 * 1024;
  }

  /// Downloads the latest prebuilt llama.cpp release archive from GitHub and
  /// extracts llama-server + its companion shared libraries into AppSupport/ai.
  static Future<void> downloadNativeEngine({
    required void Function(double progress, String status) onProgress,
  }) async {
    final preferredSuffixes = Platform.isWindows
        ? [
            'bin-win-cpu-x64.zip',
            'bin-win-avx2-x64.zip',
            'bin-win-vulkan-x64.zip',
          ]
        : Platform.isMacOS
            ? ['bin-macos-arm64.zip', 'bin-macos-x64.zip']
            : ['bin-ubuntu-x64.zip', 'bin-ubuntu-vulkan-x64.zip'];

    final client = HttpClient();
    try {
      onProgress(0.05, 'Checking recent llama.cpp releases...');
      final req = await client.getUrl(
        Uri.parse(
            'https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=10'),
      );
      req.headers.set('User-Agent', 'AYReader');
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException('GitHub API error (${res.statusCode})');
      }
      final body = await utf8.decodeStream(res);
      final releases = (jsonDecode(body) as List).cast<Map<String, dynamic>>();

      Map<String, dynamic>? chosenAsset;
      for (final release in releases) {
        final assets =
            (release['assets'] as List?)?.cast<Map<String, dynamic>>() ??
                const [];
        for (final suffix in preferredSuffixes) {
          for (final a in assets) {
            final name = (a['name'] as String?) ?? '';
            if (name.toLowerCase().endsWith(suffix)) {
              chosenAsset = a;
              break;
            }
          }
          if (chosenAsset != null) break;
        }
        if (chosenAsset != null) break;
      }

      if (chosenAsset == null) {
        throw StateError(
            'No compatible prebuilt binary found in recent releases.');
      }

      final url = chosenAsset['browser_download_url'] as String;
      onProgress(0.1, 'Downloading ${chosenAsset['name']}...');
      final dlReq = await client.getUrl(Uri.parse(url));
      dlReq.headers.set('User-Agent', 'AYReader');
      final dlRes = await dlReq.close();
      if (dlRes.statusCode < 200 || dlRes.statusCode >= 300) {
        throw HttpException('Engine download failed (${dlRes.statusCode})');
      }

      final total = dlRes.contentLength;
      final bytes = <int>[];
      await for (final chunk in dlRes) {
        bytes.addAll(chunk);
        if (total > 0) {
          onProgress(
            0.1 + 0.75 * (bytes.length / total).clamp(0.0, 1.0),
            'Downloading ${(bytes.length / (1024 * 1024)).toStringAsFixed(1)} MB...',
          );
        }
      }

      onProgress(0.9, 'Extracting $serverFileName...');
      final aiDir = await getAiDir();
      final archive = ZipDecoder().decodeBytes(bytes);
      final libExt = Platform.isWindows
          ? '.dll'
          : Platform.isMacOS
              ? '.dylib'
              : '.so';
      for (final file in archive) {
        if (!file.isFile) continue;
        final name = p.basename(file.name);
        final lower = name.toLowerCase();
        if (lower == serverFileName ||
            lower.endsWith(libExt) ||
            lower.contains('.so.')) {
          final out = File(p.join(aiDir.path, name));
          try {
            await out.writeAsBytes(file.content as List<int>, flush: true);
          } on FileSystemException {
            // If a DLL is already loaded in the current process (Windows lock),
            // keep the existing file if it's already present.
            if (!out.existsSync()) rethrow;
          }
          if (!Platform.isWindows && lower == serverFileName) {
            await Process.run('chmod', ['+x', out.path]);
          }
        }
      }
      onProgress(1.0, 'Engine ready.');
    } finally {
      client.close();
    }
  }

  static Future<void> downloadModel({
    required void Function(double progress, int receivedMb, int totalMb)
        onProgress,
  }) async {
    final modelFile = await getModelFile();
    final tmpFile = File('${modelFile.path}.tmp');
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(modelUrl));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Download failed (${response.statusCode})');
      }

      final total = response.contentLength;
      var received = 0;
      final sink = tmpFile.openWrite();
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        final frac = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress(
          frac,
          (received / (1024 * 1024)).round(),
          total > 0 ? (total / (1024 * 1024)).round() : 0,
        );
      }
      await sink.close();
      if (modelFile.existsSync()) modelFile.deleteSync();
      tmpFile.renameSync(modelFile.path);
    } finally {
      client.close();
      if (tmpFile.existsSync()) {
        try {
          tmpFile.deleteSync();
        } catch (_) {}
      }
    }
  }

  static String _formatIntroLines(Iterable<String> rawChunks) {
    final lines = <String>[];
    var totalLen = 0;
    for (final chunk in rawChunks) {
      for (final rawLine in chunk.split(RegExp(r'\r?\n'))) {
        final line = rawLine.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
        if (line.isEmpty) continue;
        // Skip common arXiv / page-number watermarks at the very top
        if (RegExp(r'^arXiv:\S+', caseSensitive: false).hasMatch(line)) {
          continue;
        }
        if (RegExp(r'^\d{1,3}$').hasMatch(line)) continue;
        if (lines.length >= 10 || (lines.length >= 3 && totalLen + line.length > 480)) {
          return lines.join('\n');
        }
        lines.add(line);
        totalLen += line.length + 1;
      }
    }
    return lines.join('\n');
  }

  /// Extracts the opening lines of text from the book's first page(s).
  static Future<String> extractIntroSnippet(Book book) async {
    try {
      if (book.format == 'pdf') {
        PdfDocument? doc;
        try {
          doc = await PdfDocument.openFile(book.path);
          final chunks = <String>[];
          final maxPages = doc.pages.length < 2 ? doc.pages.length : 2;
          for (var i = 0; i < maxPages; i++) {
            final page = doc.pages[i];
            final raw = await page.loadText();
            if (raw != null && raw.fullText.trim().isNotEmpty) {
              chunks.add(raw.fullText);
            }
            if (chunks.join('\n').length >= 600) break;
          }
          return _formatIntroLines(chunks);
        } finally {
          await doc?.dispose();
        }
      } else {
        final doc = await compute(loadDoc, book.path);
        return _formatIntroLines(doc.paragraphs.take(12));
      }
    } catch (_) {
      return '';
    }
  }

  static Future<int> _findFreePort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }

  /// Runs local GGUF inference across [books] using the bundled llama-server
  /// sidecar on loopback, and invokes [onBookRenamed] for each.
  static Future<void> enhanceTitles({
    required List<Book> books,
    required void Function(int index, int total, Book book) onProgress,
    required void Function(Book book, String newTitle) onBookRenamed,
    bool Function()? isCancelled,
  }) async {
    final serverFile = await findServerBinary();
    if (serverFile == null) {
      throw StateError('Missing $serverFileName');
    }
    final modelFile = await getModelFile();
    if (!modelFile.existsSync()) {
      throw StateError('Model not downloaded');
    }

    final port = await _findFreePort();
    final proc = await Process.start(
      serverFile.path,
      [
        '-m',
        modelFile.path,
        '--host',
        '127.0.0.1',
        '--port',
        '$port',
        '-c',
        '1024',
        '-ngl',
        '0',
      ],
      workingDirectory: serverFile.parent.path,
    );

    final client = HttpClient();
    try {
      // Wait for server health endpoint
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      var ready = false;
      while (DateTime.now().isBefore(deadline)) {
        if (isCancelled?.call() == true) return;
        try {
          final req = await client
              .getUrl(Uri.parse('http://127.0.0.1:$port/health'));
          final res = await req.close();
          await res.drain<void>();
          if (res.statusCode == 200) {
            ready = true;
            break;
          }
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 300));
      }
      if (!ready) {
        throw StateError('Local AI engine did not become ready in time.');
      }

      for (var i = 0; i < books.length; i++) {
        if (isCancelled?.call() == true) break;
        final book = books[i];
        onProgress(i + 1, books.length, book);

        final intro = await extractIntroSnippet(book);
        final generated =
            await _inferChat(client, port, book.rawTitle, intro);
        final cleaned = _cleanGeneratedTitle(generated);
        if (cleaned.isNotEmpty) {
          onBookRenamed(book, cleaned);
        }
      }
    } finally {
      client.close();
      proc.kill();
    }
  }

  static Future<String> _inferChat(
    HttpClient client,
    int port,
    String rawFilename,
    String introText,
  ) async {
    final excerpt = introText.isEmpty ? '(no text extracted)' : introText;
    final req = await client
        .postUrl(Uri.parse('http://127.0.0.1:$port/v1/chat/completions'));
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({
      'messages': [
        {
          'role': 'system',
          'content':
              'You are a librarian extracting document titles. '
                  'Given a filename and the first lines of a book or academic paper, '
                  'return ONLY the exact main title (usually the first 1-3 lines before authors, affiliations, or abstract). '
                  'Never return author names, institutions, or lists of keywords/models from the body. '
                  'Reply with ONLY the clean title, no quotes or explanation.',
        },
        {
          'role': 'user',
          'content': 'Filename: $rawFilename\n\nFirst lines:\n$excerpt',
        },
      ],
      'temperature': 0.05,
      'max_tokens': 64,
    }));

    final res = await req.close();
    final body = await utf8.decodeStream(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return '';
    }
    final json = jsonDecode(body) as Map<String, dynamic>;
    final choices = json['choices'] as List?;
    if (choices == null || choices.isEmpty) return '';
    final msg = choices.first['message'] as Map<String, dynamic>?;
    return (msg?['content'] as String?) ?? '';
  }

  static String _cleanGeneratedTitle(String raw) {
    var s = raw.split('\n').first.trim();
    s = s.replaceAll(RegExp(r'^["\x27*`]+|["\x27*`]+$'), '').trim();
    if (s.toLowerCase().startsWith('title:')) {
      s = s.substring(6).trim();
    }
    if (s.length > 120) {
      s = s.substring(0, 120).trim();
    }
    return s;
  }
}
