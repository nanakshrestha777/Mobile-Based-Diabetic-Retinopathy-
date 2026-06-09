import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast.dart';
import 'package:sembast/sembast_io.dart';

import 'screening_record.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _dbFileName = 'nayan.db';
  static const String _screeningsStoreName = 'screenings';

  final StoreRef<int, Map<String, Object?>> _screeningsStore =
      intMapStoreFactory.store(_screeningsStoreName);

  Database? _db;

  Future<Database> get database async {
    if (_db != null) {
      return _db!;
    }
    _db = await _openDatabase();
    return _db!;
  }

  Future<void> init() async {
    await database;
  }

  Future<Database> _openDatabase() async {
    final directory = await getApplicationDocumentsDirectory();
    final dbPath = path.join(directory.path, _dbFileName);
    return databaseFactoryIo.openDatabase(dbPath);
  }

  Future<int> insertScreening(ScreeningRecord record) async {
    final db = await database;
    return _screeningsStore.add(db, record.toMap());
  }

  Future<void> updateNotes(int id, String notes) async {
    final db = await database;
    await _screeningsStore.record(id).update(db, <String, Object?>{'notes': notes});
  }

  Future<List<ScreeningRecord>> getAllScreenings() async {
    final db = await database;
    final snapshots = await _screeningsStore.find(
      db,
      finder: Finder(sortOrders: <SortOrder>[SortOrder('createdAt', false)]),
    );

    return snapshots
        .map((snapshot) => ScreeningRecord.fromMap(snapshot.key, snapshot.value))
        .toList(growable: false);
  }

  Future<void> clearAllScreenings() async {
    final db = await database;
    await _screeningsStore.delete(db);
  }
}
