import 'package:flutter_riverpod/flutter_riverpod.dart';

final shelfProvider = StateProvider<String>((ref) => 'All books');
final queryProvider = StateProvider<String>((ref) => '');
final sortProvider = StateProvider<String>((ref) => 'Recent');
final formatFilterProvider = StateProvider<String>((ref) => 'All');
final viewModeProvider = StateProvider<String>((ref) => 'grid');
