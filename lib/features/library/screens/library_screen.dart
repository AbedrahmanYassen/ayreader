import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/dialogs.dart';
import '../models/book.dart';
import '../providers/library_filter_providers.dart';
import '../providers/library_provider.dart';
import '../../reader/screens/reader_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});
  @override
  ConsumerState<LibraryScreen> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(storeProvider.notifier).load();
      await _autoScan();
    });
  }

  Future<void> _autoScan() async {
    final base = Platform.environment['USERPROFILE'];
    final folders = <String>[
      '$base\\Downloads',
      '$base\\Documents',
      '$base\\Desktop',
    ];
    // Add D:\ if it exists (user mentioned having PDFs there)
    if (Directory('D:\\').existsSync()) folders.add('D:\\');
    for (final folder in folders) {
      try {
        if (Directory(folder).existsSync()) {
          await ref.read(storeProvider.notifier).scan(folder);
        }
      } catch (_) {}
    }
  }

  static const flags = {
    'Favorites': 'fav',
    'To read': 'toRead',
    'Have read': 'read'
  };

  bool inShelf(Book b) {
    final shelf = ref.read(shelfProvider);
    final formatFilter = ref.read(formatFilterProvider);
    final matchesShelf = switch (shelf) {
      'All books' => true,
      'Reading now' => b.opened > 0 && !b.flag('read'),
      _ => flags.containsKey(shelf)
          ? b.flag(flags[shelf]!)
          : b.collections.contains(shelf),
    };
    final matchesFormat =
        formatFilter == 'All' || b.format == formatFilter.toLowerCase();
    return matchesShelf && matchesFormat;
  }

  Future<void> addFiles() async {
    final files = await openFiles(acceptedTypeGroups: [
      const XTypeGroup(label: 'Books', extensions: formats)
    ]);
    ref.read(storeProvider.notifier).add(files.map((f) => f.path));
  }

  Future<void> addFolder() async {
    final dir = await getDirectoryPath();
    if (dir == null) return;
    final found = await Directory(dir)
        .list(recursive: true, followLinks: false)
        .handleError((_) {})
        .where((e) => e is File)
        .map((e) => e.path)
        .toList();
    ref.read(storeProvider.notifier).add(found);
  }

  Future<void> open(Book b) async {
    if (!File(b.path).existsSync()) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('File not found: ${b.path}')));
      return;
    }
    b.data['opened'] = DateTime.now().millisecondsSinceEpoch;
    ref.read(storeProvider.notifier).save();
    await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReaderScreen(book: b),
        ));
    ref.read(storeProvider.notifier).save();
  }

  Widget bookMenu(Book b) => PopupMenuButton<String>(
        onSelected: (v) {
          final store = ref.read(storeProvider.notifier);
          if (v == 'remove') {
            store.removeBook(b);
            return;
          } else if (flags.containsKey(v)) {
            b.data[flags[v]!] = !b.flag(flags[v]!);
          } else {
            b.collections.contains(v)
                ? b.collections.remove(v)
                : b.collections.add(v);
          }
          store.save();
        },
        itemBuilder: (_) => [
          for (final e in flags.entries)
            CheckedPopupMenuItem(
                value: e.key, checked: b.flag(e.value), child: Text(e.key)),
          for (final c in ref.read(storeProvider).collections)
            CheckedPopupMenuItem(
                value: c, checked: b.collections.contains(c), child: Text(c)),
          const PopupMenuItem(
              value: 'remove', child: Text('Remove from library')),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(storeProvider);
    final shelf = ref.watch(shelfProvider);
    final query = ref.watch(queryProvider);
    final sort = ref.watch(sortProvider);
    final formatFilter = ref.watch(formatFilterProvider);
    final books = store.books
        .where((b) => inShelf(b) && b.title.toLowerCase().contains(query))
        .toList()
      ..sort((a, b) => switch (sort) {
            'Name' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            'Format' => a.format.compareTo(b.format),
            _ => b.opened.compareTo(a.opened),
          });
    Widget sidebar() => ListView(padding: const EdgeInsets.all(8), children: [
          Image.asset('assets/logo.png', height: 130, fit: BoxFit.cover),
          for (final s in [
            'All books',
            'Reading now',
            ...flags.keys,
            ...store.collections
          ])
            ListTile(
                title: Text(s),
                selected: s == shelf,
                onTap: () {
                  ref.read(shelfProvider.notifier).state = s;
                  if (Scaffold.of(context).hasDrawer) Navigator.pop(context);
                }),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('New collection'),
            onTap: () async {
              final name =
                  (await askText(context, 'New collection'))?.trim() ?? '';
              const reserved = [
                'All books',
                'Reading now',
                'Favorites',
                'To read',
                'Have read',
                'remove'
              ];
              if (name.isEmpty ||
                  reserved.contains(name) ||
                  store.collections.contains(name)) {
                return;
              }
              ref.read(storeProvider.notifier).addCollection(name);
            },
          ),
        ]);
    final content = Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 760;
          final search = TextField(
            decoration: const InputDecoration(
                hintText: 'Search library', prefixIcon: Icon(Icons.search)),
            onChanged: (v) =>
                ref.read(queryProvider.notifier).state = v.toLowerCase(),
          );
          final controls = Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String>(
                  value: sort,
                  items: [
                    for (final s in ['Recent', 'Name', 'Format'])
                      DropdownMenuItem(value: s, child: Text(s))
                  ],
                  onChanged: (v) => ref.read(sortProvider.notifier).state = v!),
              DropdownButton<String>(
                  value: formatFilter,
                  items: [
                    for (final f in [
                      'All',
                      ...formats.map((e) => e.toUpperCase())
                    ])
                      DropdownMenuItem(value: f, child: Text(f))
                  ],
                  onChanged: (v) =>
                      ref.read(formatFilterProvider.notifier).state = v!),
              FilledButton.icon(
                  onPressed: addFiles,
                  icon: const Icon(Icons.add),
                  label: const Text('Add books')),
              OutlinedButton.icon(
                  onPressed: addFolder,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: const Text('Add folder')),
            ],
          );
          return compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [search, const SizedBox(height: 8), controls])
              : Row(children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  controls,
                ]);
        }),
      ),
      Expanded(
        child: books.isEmpty
            ? const Center(
                child: Text('No books here. Use “Add books” or “Add folder”.'))
            : GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    childAspectRatio: .68,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12),
                itemCount: books.length,
                itemBuilder: (_, i) {
                  final b = books[i];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => open(b),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                                child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(b.title,
                                        maxLines: 6,
                                        overflow: TextOverflow.ellipsis))),
                            LinearProgressIndicator(value: b.progress),
                            Row(children: [
                              const SizedBox(width: 12),
                              Text(b.format.toUpperCase()),
                              const Spacer(),
                              bookMenu(b),
                            ]),
                          ]),
                    ),
                  );
                }),
      ),
    ]);
    return Scaffold(
      appBar: MediaQuery.sizeOf(context).width < 900
          ? AppBar(
              title: const Text('AYReader'),
              leading: Builder(
                  builder: (context) => IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: () => Scaffold.of(context).openDrawer())))
          : null,
      drawer: MediaQuery.sizeOf(context).width < 900
          ? Drawer(width: 260, child: SafeArea(child: sidebar()))
          : null,
      body: Row(children: [
        if (MediaQuery.sizeOf(context).width >= 900)
          SizedBox(width: 220, child: sidebar()),
        if (MediaQuery.sizeOf(context).width >= 900)
          const VerticalDivider(width: 1),
        Expanded(child: content),
      ]),
    );
  }
}
