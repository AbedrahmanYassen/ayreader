import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'features/library/screens/library_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AyReaderApp()));
}

class AyReaderApp extends StatelessWidget {
  const AyReaderApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AYReader',
        debugShowCheckedModeBanner: false,
        theme: ayReaderTheme,
        home: const LibraryScreen(),
      );
}
