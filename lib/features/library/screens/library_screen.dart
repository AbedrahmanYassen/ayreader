import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/dialogs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/ai_title_service.dart';
import '../../reader/screens/reader_screen.dart';
import '../models/book.dart';
import '../providers/library_filter_providers.dart';
import '../providers/library_provider.dart';
import '../widgets/ai_title_dialog.dart';
import '../widgets/book_card.dart';
import '../widgets/continue_reading_banner.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({this.initialFilePath, super.key});

  final String? initialFilePath;

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<LibraryScreen> {
  bool _selectionMode = false;
  final Set<String> _selectedPaths = {};

  void _toggleSelection(Book b) {
    setState(() {
      if (!_selectedPaths.remove(b.path)) {
        _selectedPaths.add(b.path);
      }
      _selectionMode = _selectedPaths.isNotEmpty;
    });
  }

  void _enterSelectionMode() => setState(() => _selectionMode = true);

  void _exitSelectionMode() => setState(() {
        _selectionMode = false;
        _selectedPaths.clear();
      });

  Future<void> _deleteBooksFromDevice(List<Book> targets) async {
    if (targets.isEmpty) return;
    final confirmed = await confirmDeleteFromDevice(
      context,
      titles: [for (final b in targets) b.title],
      singleFilePath: targets.length == 1 ? targets.first.path : null,
    );
    if (!confirmed || !mounted) return;

    final result = await ref
        .read(storeProvider.notifier)
        .deleteBooksFromDevice(targets);
    if (!mounted) return;

    setState(() {
      for (final b in targets) {
        _selectedPaths.remove(b.path);
      }
      if (_selectedPaths.isEmpty) {
        _selectionMode = false;
      }
    });

    final msg = result.failed.isEmpty
        ? (result.deleted == 1
            ? 'Deleted "${targets.first.title}" from device'
            : 'Deleted ${result.deleted} files from device')
        : 'Deleted ${result.deleted} file(s); failed to delete: ${result.failed.join(', ')}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(storeProvider.notifier).load();
      final initial = widget.initialFilePath;
      if (initial != null && mounted) {
        ref.read(storeProvider.notifier).add([initial]);
        final target = ref.read(storeProvider).books.where(
              (b) => b.path.toLowerCase() == initial.toLowerCase(),
            ).firstOrNull;
        if (target != null && mounted) {
          open(target);
        }
      }
      await _autoScan();
    });
  }

  Future<void> _autoScan() async {
    final base = Platform.environment['USERPROFILE'];
    final folders = <String>[
      if (base != null) ...[
        '$base\\Downloads',
        '$base\\Documents',
        '$base\\Desktop',
      ],
    ];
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
    'Have read': 'read',
  };

  static const _shelfIcons = {
    'All books': Icons.auto_stories_outlined,
    'Reading now': Icons.local_library_outlined,
    'Favorites': Icons.favorite_border_rounded,
    'To read': Icons.bookmark_border_rounded,
    'Have read': Icons.check_circle_outline_rounded,
  };

  bool _matchesShelf(Book b, String shelf) => switch (shelf) {
        'All books' => true,
        'Reading now' => b.opened > 0 && !b.flag('read'),
        _ => flags.containsKey(shelf)
            ? b.flag(flags[shelf]!)
            : b.collections.contains(shelf),
      };

  bool inShelf(Book b) {
    final shelf = ref.read(shelfProvider);
    final formatFilter = ref.read(formatFilterProvider);
    final matchesFormat =
        formatFilter == 'All' || b.format == formatFilter.toLowerCase();
    return _matchesShelf(b, shelf) && matchesFormat;
  }

  Future<void> addFiles() async {
    final files = await openFiles(acceptedTypeGroups: [
      const XTypeGroup(label: 'Books', extensions: formats),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('File not found: ${b.path}')),
      );
      return;
    }
    b.data['opened'] = DateTime.now().millisecondsSinceEpoch;
    ref.read(storeProvider.notifier).save();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReaderScreen(book: b)),
    );
    ref.read(storeProvider.notifier).save();
  }

  Widget bookMenu(Book b) => PopupMenuButton<String>(
        padding: EdgeInsets.zero,
        iconSize: 18,
        tooltip: 'Book options',
        onSelected: (v) async {
          final store = ref.read(storeProvider.notifier);
          if (v == 'remove') {
            store.removeBook(b);
            return;
          } else if (v == 'delete_device') {
            await _deleteBooksFromDevice([b]);
            return;
          } else if (v == 'ai_title') {
            await _generateSingleAiTitle(b);
            return;
          } else if (v == 'rename') {
            final updated = await askText(
              context,
              'Edit display title',
              hintText: b.rawTitle,
              initialValue: b.title,
            );
            if (updated == null || updated.trim().isEmpty) return;
            b.data['customTitle'] = updated.trim();
          } else if (v == 'reset_title') {
            b.data.remove('customTitle');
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
              value: e.key,
              checked: b.flag(e.value),
              child: Text(e.key),
            ),
          if (ref.read(storeProvider).collections.isNotEmpty)
            const PopupMenuDivider(),
          for (final c in ref.read(storeProvider).collections)
            CheckedPopupMenuItem(
              value: c,
              checked: b.collections.contains(c),
              child: Text(c),
            ),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'ai_title',
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 16),
                SizedBox(width: 8),
                Text('Generate AI title'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'rename',
            child: Text('Edit display title'),
          ),
          if ((b.data['customTitle'] as String?)?.trim().isNotEmpty == true)
            PopupMenuItem(
              value: 'reset_title',
              child: Text('Reset to filename (${b.rawTitle})'),
            ),
          const PopupMenuItem(
            value: 'remove',
            child: Text('Remove from library'),
          ),
          const PopupMenuItem(
            value: 'delete_device',
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded, size: 16),
                SizedBox(width: 8),
                Text('Delete from device'),
              ],
            ),
          ),
        ],
      );

  Future<void> _generateSingleAiTitle(Book b) async {
    final server = await AiTitleService.findServerBinary();
    final hasModel = await AiTitleService.isModelDownloaded();
    if (!mounted) return;
    if (server == null || !hasModel) {
      await showDialog(context: context, builder: (_) => const AiTitleDialog());
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Generating AI title for ${b.rawTitle}...')),
    );
    try {
      String? generated;
      await AiTitleService.enhanceTitles(
        books: [b],
        onProgress: (_, __, ___) {},
        onBookRenamed: (book, newTitle) {
          book.data['customTitle'] = newTitle;
          generated = newTitle;
          ref.read(storeProvider.notifier).save();
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            generated != null
                ? 'AI title saved: $generated'
                : 'Could not infer a better title.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI title failed: $e')),
      );
    }
  }

  Future<void> _createCollection() async {
    final store = ref.read(storeProvider);
    final name = (await askText(
              context,
              'New collection',
              hintText: 'e.g. Sci-Fi, Philosophy, Research',
              confirmLabel: 'Create',
            ))
            ?.trim() ??
        '';
    const reserved = [
      'All books',
      'Reading now',
      'Favorites',
      'To read',
      'Have read',
      'remove',
    ];
    if (name.isEmpty ||
        reserved.contains(name) ||
        store.collections.contains(name)) {
      return;
    }
    ref.read(storeProvider.notifier).addCollection(name);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final store = ref.watch(storeProvider);
    final shelf = ref.watch(shelfProvider);
    final query = ref.watch(queryProvider);
    final sort = ref.watch(sortProvider);
    final formatFilter = ref.watch(formatFilterProvider);
    final viewMode = ref.watch(viewModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final books = store.books
        .where((b) => inShelf(b) && b.title.toLowerCase().contains(query))
        .toList()
      ..sort((a, b) => switch (sort) {
            'Name' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            'Format' => a.format.compareTo(b.format),
            _ => b.opened.compareTo(a.opened),
          });

    final continueBook = (shelf == 'All books' && query.isEmpty)
        ? store.books
            .where((b) => b.opened > 0 && !b.flag('read'))
            .fold<Book?>(
              null,
              (best, b) => best == null || b.opened > best.opened ? b : best,
            )
        : null;

    Widget sidebar() => Container(
          color: p.sidebar,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Brand header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/logo.png',
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AYReader',
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            '${store.books.length} books',
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                      child: Text(
                        'LIBRARY',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    for (final s in [
                      'All books',
                      'Reading now',
                      ...flags.keys,
                    ])
                      _SidebarItem(
                        label: s,
                        icon: _shelfIcons[s] ?? Icons.book_outlined,
                        count: store.books
                            .where((b) => _matchesShelf(b, s))
                            .length,
                        selected: s == shelf,
                        onTap: () {
                          ref.read(shelfProvider.notifier).state = s;
                          if (!wide) Navigator.pop(context);
                        },
                      ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 4, 6),
                      child: Row(
                        children: [
                          Text(
                            'COLLECTIONS',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: p.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'New collection',
                            icon: Icon(Icons.add_rounded,
                                size: 18, color: p.textSecondary),
                            visualDensity: VisualDensity.compact,
                            onPressed: _createCollection,
                          ),
                        ],
                      ),
                    ),
                    if (store.collections.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Text(
                          'No collections yet',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.textSecondary.withAlpha(180),
                          ),
                        ),
                      ),
                    for (final c in store.collections)
                      _SidebarItem(
                        label: c,
                        icon: Icons.folder_outlined,
                        count: store.books
                            .where((b) => b.collections.contains(c))
                            .length,
                        selected: c == shelf,
                        onTap: () {
                          ref.read(shelfProvider.notifier).state = c;
                          if (!wide) Navigator.pop(context);
                        },
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.border),
              // AI Title Enhancer & Theme toggle footer
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => const AiTitleDialog(),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.accent.withAlpha(80)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 18,
                          color: p.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'AI Title Enhancer',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    ref.read(storeProvider.notifier).setSetting(
                          'appTheme',
                          isDark ? 'light' : 'dark',
                          notify: true,
                        );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          size: 18,
                          color: p.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isDark ? 'Warm Paper Mode' : 'Obsidian Dark Mode',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Header & Controls
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 960;
              final headerTitle = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shelf,
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${books.length} ${books.length == 1 ? 'book' : 'books'}',
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                ],
              );

              final search = SizedBox(
                width: compact ? double.infinity : 240,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search titles...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                  ),
                  onChanged: (v) =>
                      ref.read(queryProvider.notifier).state = v.toLowerCase(),
                ),
              );

              final controls = Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _DropdownPill(
                    value: sort,
                    items: const ['Recent', 'Name', 'Format'],
                    prefix: 'Sort: ',
                    onChanged: (v) => ref.read(sortProvider.notifier).state = v,
                  ),
                  _DropdownPill(
                    value: formatFilter,
                    items: ['All', ...formats.map((e) => e.toUpperCase())],
                    onChanged: (v) =>
                        ref.read(formatFilterProvider.notifier).state = v,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ViewToggleButton(
                          icon: Icons.grid_view_rounded,
                          selected: viewMode == 'grid',
                          tooltip: 'Grid view',
                          onTap: () =>
                              ref.read(viewModeProvider.notifier).state = 'grid',
                        ),
                        _ViewToggleButton(
                          icon: Icons.view_list_rounded,
                          selected: viewMode == 'list',
                          tooltip: 'List view',
                          onTap: () =>
                              ref.read(viewModeProvider.notifier).state = 'list',
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: addFiles,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add books'),
                  ),
                  OutlinedButton.icon(
                    onPressed: addFolder,
                    icon: const Icon(Icons.create_new_folder_outlined,
                        size: 18),
                    label: const Text('Folder'),
                  ),
                  if (books.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _selectionMode
                          ? _exitSelectionMode
                          : _enterSelectionMode,
                      icon: Icon(
                        _selectionMode
                            ? Icons.close_rounded
                            : Icons.checklist_rounded,
                        size: 18,
                      ),
                      label: Text(_selectionMode ? 'Cancel' : 'Select'),
                    ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerTitle,
                    const SizedBox(height: 12),
                    search,
                    const SizedBox(height: 10),
                    controls,
                  ],
                );
              }
              return Row(
                children: [
                  headerTitle,
                  const SizedBox(width: 16),
                  search,
                  const SizedBox(width: 10),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: controls,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (_selectionMode)
          _SelectionActionBar(
            selectedCount: books
                .where((b) => _selectedPaths.contains(b.path))
                .length,
            totalCount: books.length,
            onSelectAll: () => setState(() {
              final allSelected =
                  books.every((b) => _selectedPaths.contains(b.path));
              if (allSelected) {
                for (final b in books) {
                  _selectedPaths.remove(b.path);
                }
              } else {
                for (final b in books) {
                  _selectedPaths.add(b.path);
                }
              }
            }),
            onDeleteSelected: () {
              final selectedBooks = books
                  .where((b) => _selectedPaths.contains(b.path))
                  .toList();
              _deleteBooksFromDevice(selectedBooks);
            },
            onCancel: _exitSelectionMode,
          ),
        if (continueBook != null && !_selectionMode)
          ContinueReadingBanner(
            book: continueBook,
            onResume: () => open(continueBook),
          ),
        Expanded(
          child: books.isEmpty
              ? _EmptyLibraryState(
                  hasQuery: query.isNotEmpty,
                  onAddBooks: addFiles,
                  onAddFolder: addFolder,
                )
              : viewMode == 'list'
                  ? ListView.builder(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                      itemCount: books.length,
                      itemBuilder: (_, i) {
                        final b = books[i];
                        return BookListTile(
                          book: b,
                          onOpen: () => open(b),
                          menuBuilder: (_) => bookMenu(b),
                          onDelete: () => _deleteBooksFromDevice([b]),
                          isSelected: _selectedPaths.contains(b.path),
                          selectionMode: _selectionMode,
                          onToggleSelect: () => _toggleSelection(b),
                        );
                      },
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 210,
                        childAspectRatio: 0.64,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 18,
                      ),
                      itemCount: books.length,
                      itemBuilder: (_, i) {
                        final b = books[i];
                        return BookCard(
                          book: b,
                          onOpen: () => open(b),
                          menuBuilder: (_) => bookMenu(b),
                          onDelete: () => _deleteBooksFromDevice([b]),
                          isSelected: _selectedPaths.contains(b.path),
                          selectionMode: _selectionMode,
                          onToggleSelect: () => _toggleSelection(b),
                        );
                      },
                    ),
        ),
      ],
    );

    return Scaffold(
      appBar: wide
          ? null
          : AppBar(
              title: const Text('AYReader',
                  style: TextStyle(fontFamily: 'Georgia')),
              leading: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
            ),
      drawer: wide ? null : Drawer(width: 260, child: SafeArea(child: sidebar())),
      body: Row(
        children: [
          if (wide) SizedBox(width: 248, child: sidebar()),
          if (wide) VerticalDivider(width: 1, color: p.border),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? p.accent : p.textSecondary,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? p.textPrimary : p.textSecondary,
                  ),
                ),
              ),
              if (count > 0)
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? p.accent : p.textSecondary.withAlpha(170),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DropdownPill extends StatelessWidget {
  const _DropdownPill({
    required this.value,
    required this.items,
    required this.onChanged,
    this.prefix = '',
  });

  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: p.textPrimary,
          ),
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              size: 18, color: p.textSecondary),
          items: [
            for (final item in items)
              DropdownMenuItem(
                value: item,
                child: Text('$prefix$item'),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _ViewToggleButton extends StatelessWidget {
  const _ViewToggleButton({
    required this.icon,
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            icon,
            size: 18,
            color: selected ? p.accent : p.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _EmptyLibraryState extends StatelessWidget {
  const _EmptyLibraryState({
    required this.hasQuery,
    required this.onAddBooks,
    required this.onAddFolder,
  });

  final bool hasQuery;
  final VoidCallback onAddBooks;
  final VoidCallback onAddFolder;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: p.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasQuery
                    ? Icons.search_off_rounded
                    : Icons.auto_stories_rounded,
                size: 34,
                color: p.accent,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              hasQuery ? 'No matching books' : 'Your shelf is quiet',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasQuery
                  ? 'Try a different title or clear your format filter.'
                  : 'Import EPUB, PDF, FB2, TXT, or DOCX files to start reading.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: p.textSecondary),
            ),
            if (!hasQuery) ...[
              const SizedBox(height: 22),
              Wrap(
                spacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: onAddBooks,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add books'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onAddFolder,
                    icon: const Icon(Icons.create_new_folder_outlined,
                        size: 18),
                    label: const Text('Scan folder'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SelectionActionBar extends StatelessWidget {
  const _SelectionActionBar({
    required this.selectedCount,
    required this.totalCount,
    required this.onSelectAll,
    required this.onDeleteSelected,
    required this.onCancel,
  });

  final int selectedCount;
  final int totalCount;
  final VoidCallback onSelectAll;
  final VoidCallback onDeleteSelected;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final allSelected = totalCount > 0 && selectedCount == totalCount;

    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.accent.withAlpha(120)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.checklist_rounded, size: 18, color: p.accent),
              const SizedBox(width: 8),
              Text(
                '$selectedCount selected',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              TextButton(
                onPressed: onSelectAll,
                child: Text(allSelected ? 'Deselect all' : 'Select all'),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: onCancel,
                child: const Text('Done'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: errorColor,
                  foregroundColor: Colors.white,
                ),
                onPressed: selectedCount > 0 ? onDeleteSelected : null,
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: Text(
                  selectedCount > 0
                      ? 'Delete from device ($selectedCount)'
                      : 'Delete from device',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
