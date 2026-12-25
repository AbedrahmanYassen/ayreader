import 'book.dart';

class StoreState {
  const StoreState({
    this.books = const [],
    this.settings = const {},
    this.collections = const [],
  });

  final List<Book> books;
  final Map<String, dynamic> settings;
  final List<String> collections;

  StoreState copyWith({
    List<Book>? books,
    Map<String, dynamic>? settings,
    List<String>? collections,
  }) =>
      StoreState(
        books: books ?? this.books,
        settings: settings ?? this.settings,
        collections: collections ?? this.collections,
      );
}
