import 'package:drift/drift.dart';

/// Simple key/value store for app-level settings (e.g. the current storage
/// mode). A Drift table rather than shared_preferences, so there's a single
/// persistence mechanism in the app rather than two.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
