import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'reader.dart';
import 'store.dart';

final store = Store();
const navy = Color(0xFF020B26), blue = Color(0xFF4A9DFF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  runApp(MaterialApp(
    title: 'AYReader',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark).copyWith(surface: navy)),
    home: const Library(),
  ));
}

Future<String?> askText(BuildContext context, String title) {
  var value = '';
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(autofocus: true, onChanged: (v) => value = v, onSubmitted: (v) => Navigator.pop(c, v)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, value), child: const Text('Save')),
      ],
    ),
  );
}

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  String shelf = 'All books', query = '', sort = 'Recent';
  static const flags = {'Favorites': 'fav', 'To read': 'toRead', 'Have read': 'read'};

  bool inShelf(Book b) => switch (shelf) {
        'All books' => true,
        'Reading now' => b.opened > 0 && !b.flag('read'),
        _ => flags.containsKey(shelf) ? b.flag(flags[shelf]!) : b.collections.contains(shelf),
      };

  Future<void> addFiles() async {
    final files = await openFiles(acceptedTypeGroups: [const XTypeGroup(label: 'Books', extensions: formats)]);
    store.add(files.map((f) => f.path));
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
    store.add(found);
  }

  Future<void> open(Book b) async {
    if (!File(b.path).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('File not found: ${b.path}')));
      return;
    }
    b.data['opened'] = DateTime.now().millisecondsSinceEpoch;
    store.save();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => Reader(b)));
    store.save();
  }

  Widget bookMenu(Book b) => PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'remove') {
            store.books.remove(b);
          } else if (flags.containsKey(v)) {
            b.data[flags[v]!] = !b.flag(flags[v]!);
          } else {
            b.collections.contains(v) ? b.collections.remove(v) : b.collections.add(v);
          }
          store.save();
        },
        itemBuilder: (_) => [
          for (final e in flags.entries) CheckedPopupMenuItem(value: e.key, checked: b.flag(e.value), child: Text(e.key)),
          for (final c in store.collections)
            CheckedPopupMenuItem(value: c, checked: b.collections.contains(c), child: Text(c)),
          const PopupMenuItem(value: 'remove', child: Text('Remove from library')),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final books = store.books.where((b) => inShelf(b) && b.title.toLowerCase().contains(query)).toList()
              ..sort((a, b) => switch (sort) {
                    'Name' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
                    'Format' => a.format.compareTo(b.format),
                    _ => b.opened.compareTo(a.opened),
                  });
            return Row(children: [
              SizedBox(
                width: 220,
                child: ListView(padding: const EdgeInsets.all(8), children: [
                  Image.asset('assets/logo.png', height: 130, fit: BoxFit.cover),
                  for (final s in ['All books', 'Reading now', ...flags.keys, ...store.collections])
                    ListTile(title: Text(s), selected: s == shelf, onTap: () => setState(() => shelf = s)),
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: const Text('New collection'),
                    onTap: () async {
                      final name = (await askText(context, 'New collection'))?.trim() ?? '';
                      const reserved = ['All books', 'Reading now', 'Favorites', 'To read', 'Have read', 'remove'];
                      if (name.isEmpty || reserved.contains(name) || store.collections.contains(name)) return;
                      store.collections.add(name);
                      store.save();
                    },
                  ),
                ]),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(
                          child: TextField(
                              decoration: const InputDecoration(hintText: 'Search library', prefixIcon: Icon(Icons.search)),
                              onChanged: (v) => setState(() => query = v.toLowerCase()))),
                      const SizedBox(width: 12),
                      DropdownButton(
                          value: sort,
                          items: [for (final s in ['Recent', 'Name', 'Format']) DropdownMenuItem(value: s, child: Text(s))],
                          onChanged: (v) => setState(() => sort = v!)),
                      const SizedBox(width: 12),
                      FilledButton(onPressed: addFiles, child: const Text('Add books')),
                      const SizedBox(width: 8),
                      OutlinedButton(onPressed: addFolder, child: const Text('Add folder')),
                    ]),
                  ),
                  Expanded(
                    child: books.isEmpty
                        ? const Center(child: Text('No books here. Use “Add books” or “Add folder”.'))
                        : GridView.builder(
                            padding: const EdgeInsets.all(12),
                            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 180, childAspectRatio: .62, mainAxisSpacing: 12, crossAxisSpacing: 12),
                            itemCount: books.length,
                            itemBuilder: (_, i) {
                              final b = books[i];
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => open(b),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                    Expanded(
                                        child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Text(b.title, maxLines: 6, overflow: TextOverflow.ellipsis))),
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
                ]),
              ),
            ]);
          },
        ),
      );
}
