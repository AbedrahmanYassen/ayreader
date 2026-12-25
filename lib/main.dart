import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdfrx/pdfrx.dart';
import 'core/theme/app_theme.dart';
import 'features/library/providers/library_provider.dart';
import 'features/library/screens/library_screen.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  final initialFilePath =
      args.where((a) => a.isNotEmpty && File(a).existsSync()).firstOrNull;
  runApp(ProviderScope(child: AyReaderApp(initialFilePath: initialFilePath)));
}

class AyReaderApp extends ConsumerWidget {
  const AyReaderApp({this.initialFilePath, super.key});

  final String? initialFilePath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = ref.watch(
      storeProvider.select((s) => s.settings['appTheme'] as String? ?? 'dark'),
    );
    return MaterialApp(
      title: 'AYReader',
      debugShowCheckedModeBanner: false,
      themeMode: appTheme == 'light' ? ThemeMode.light : ThemeMode.dark,
      theme: buildAyReaderTheme(Brightness.light),
      darkTheme: buildAyReaderTheme(Brightness.dark),
      home: LibraryScreen(initialFilePath: initialFilePath),
    );
  }
}
