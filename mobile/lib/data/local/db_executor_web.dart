import 'package:drift/drift.dart';
// ignore: deprecated_member_use
import 'package:drift/web.dart';

QueryExecutor openMemoryExecutor() => WebDatabase.withStorage(
      DriftWebStorage.volatile(),
    );

Future<QueryExecutor> openPersistentExecutor() async {
  return WebDatabase('fitness_os_db');
}
