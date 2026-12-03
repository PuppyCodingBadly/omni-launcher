import 'dart:convert';
import 'dart:ffi';

// Lutris keeps a game's categories in its SQLite database (`pga.db`), not in
// the per-game YAML: the YAML only says what the installer was told. Reading
// the database directly needs SQLite and the launcher ships no third-party
// dependencies, so the few functions needed are called through dart:ffi.

/// Returned by `sqlite3_step` while there are rows left.
const int _sqliteRow = 100;

/// `SQLITE_OPEN_READONLY`.
const int _sqliteOpenReadonly = 1;

/// Columns are NUL terminated, but a corrupt database must not walk off the
/// end of memory forever.
const int _maxCString = 64 * 1024;

/// The slug -> category names map of the Lutris databases at [dbPaths].
///
/// A native install, the flatpak and a hand-made copy can all be there and
/// they describe the same games, so every readable database is folded into one
/// map. Any failure - no `libsqlite3`, no database, no table - yields an empty
/// map rather than an exception: the games are still worth listing without
/// tags.
Future<Map<String, Set<String>>> lutrisCategoryTags(
  List<String> dbPaths,
) async {
  final tags = <String, Set<String>>{};
  final api = _openApi();
  if (api == null) return tags;
  for (final path in dbPaths) {
    for (final row in api.rows(path, _categoryQuery, 2)) {
      final slug = row[0].trim();
      final name = row[1].trim();
      if (slug.isEmpty || name.isEmpty) continue;
      tags.putIfAbsent(slug, () => <String>{}).add(name);
    }
  }
  return tags;
}

/// Slugs a readable database says are not installed.
///
/// Lutris keeps a game's row, and its YAML, after an uninstall and only marks
/// it, so the slug is what the scan needs to drop the entry. A database too old
/// to have the column answers with nothing here, which is read as "nothing is
/// known to be uninstalled", not as "everything is": a failed query must never
/// empty the library.
Future<Set<String>> lutrisUninstalledSlugs(List<String> dbPaths) async {
  final uninstalled = <String>{};
  final api = _openApi();
  if (api == null) return uninstalled;
  for (final path in dbPaths) {
    for (final row in api.rows(path, _uninstalledQuery, 1)) {
      final slug = row[0].trim();
      if (slug.isNotEmpty) uninstalled.add(slug);
    }
  }
  return uninstalled;
}

/// The SQLite entry points, or null when this system has no `libsqlite3`.
_SqliteApi? _openApi() {
  final library = _openLibrary();
  return library == null ? null : _SqliteApi.open(library);
}

/// `libsqlite3.so.0` is what the runtime package provides; the bare name is
/// the development package's link.
DynamicLibrary? _openLibrary() {
  for (final name in const ['libsqlite3.so.0', 'libsqlite3.so']) {
    try {
      return DynamicLibrary.open(name);
    } on ArgumentError {
      continue;
    }
  }
  return null;
}

typedef _OpenNative = Int32 Function(
  Pointer<Uint8>,
  Pointer<Pointer<Void>>,
  Int32,
  Pointer<Uint8>,
);
typedef _OpenDart = int Function(
  Pointer<Uint8>,
  Pointer<Pointer<Void>>,
  int,
  Pointer<Uint8>,
);

typedef _CloseNative = Int32 Function(Pointer<Void>);
typedef _CloseDart = int Function(Pointer<Void>);

typedef _PrepareNative = Int32 Function(
  Pointer<Void>,
  Pointer<Uint8>,
  Int32,
  Pointer<Pointer<Void>>,
  Pointer<Uint8>,
);
typedef _PrepareDart = int Function(
  Pointer<Void>,
  Pointer<Uint8>,
  int,
  Pointer<Pointer<Void>>,
  Pointer<Uint8>,
);

typedef _StepNative = Int32 Function(Pointer<Void>);
typedef _StepDart = int Function(Pointer<Void>);

typedef _ColumnTextNative = Pointer<Uint8> Function(Pointer<Void>, Int32);
typedef _ColumnTextDart = Pointer<Uint8> Function(Pointer<Void>, int);

typedef _FinalizeNative = Int32 Function(Pointer<Void>);
typedef _FinalizeDart = int Function(Pointer<Void>);

typedef _MallocNative = Pointer<Uint8> Function(IntPtr);
typedef _MallocDart = Pointer<Uint8> Function(int);

typedef _FreeNative = Void Function(Pointer<Uint8>);
typedef _FreeDart = void Function(Pointer<Uint8>);

/// The handful of SQLite entry points this reader needs.
///
/// Strings handed to SQLite are allocated with `sqlite3_malloc` and released
/// with `sqlite3_free`, so no libc lookup is needed on top of the database's
/// own library.
class _SqliteApi {
  _SqliteApi(
    this._open,
    this._close,
    this._prepare,
    this._step,
    this._columnText,
    this._finalize,
    this._malloc,
    this._free,
  );

  static _SqliteApi? open(DynamicLibrary library) {
    try {
      return _SqliteApi(
        library.lookupFunction<_OpenNative, _OpenDart>('sqlite3_open_v2'),
        library.lookupFunction<_CloseNative, _CloseDart>('sqlite3_close'),
        library.lookupFunction<_PrepareNative, _PrepareDart>(
          'sqlite3_prepare_v2',
        ),
        library.lookupFunction<_StepNative, _StepDart>('sqlite3_step'),
        library.lookupFunction<_ColumnTextNative, _ColumnTextDart>(
          'sqlite3_column_text',
        ),
        library.lookupFunction<_FinalizeNative, _FinalizeDart>(
          'sqlite3_finalize',
        ),
        library.lookupFunction<_MallocNative, _MallocDart>('sqlite3_malloc'),
        library.lookupFunction<_FreeNative, _FreeDart>('sqlite3_free'),
      );
    } on ArgumentError {
      return null;
    }
  }

  final _OpenDart _open;
  final _CloseDart _close;
  final _PrepareDart _prepare;
  final _StepDart _step;
  final _ColumnTextDart _columnText;
  final _FinalizeDart _finalize;
  final _MallocDart _malloc;
  final _FreeDart _free;

  /// The [columns] text columns of every row [sql] yields from one database,
  /// or nothing when it cannot be read. Nothing here throws: a database
  /// belongs to another program and may be missing, empty, mid-write, or come
  /// from a version whose schema does not have the column.
  List<List<String>> rows(String path, String sql, int columns) {
    final rows = <List<String>>[];
    final pathPtr = _string(path);
    final sqlPtr = _string(sql);
    final db = _malloc(sizeOf<Pointer<Void>>()).cast<Pointer<Void>>();
    Pointer<Void> handle = nullptr;
    try {
      if (pathPtr == null || sqlPtr == null || db == nullptr) return rows;
      db.value = nullptr;
      // A failed open can still hand back a connection object to close.
      _open(pathPtr, db, _sqliteOpenReadonly, nullptr);
      handle = db.value;
      if (handle == nullptr) return rows;
      final statementPtr = _malloc(sizeOf<Pointer<Void>>())
          .cast<Pointer<Void>>();
      if (statementPtr == nullptr) return rows;
      try {
        statementPtr.value = nullptr;
        if (_prepare(handle, sqlPtr, -1, statementPtr, nullptr) != 0) {
          return rows;
        }
        final statement = statementPtr.value;
        if (statement == nullptr) return rows;
        while (_step(statement) == _sqliteRow) {
          rows.add([
            for (var column = 0; column < columns; column++)
              _readString(_columnText(statement, column)),
          ]);
        }
      } finally {
        // The statement has to be finalized before its connection closes.
        if (statementPtr.value != nullptr) _finalize(statementPtr.value);
        _free(statementPtr.cast<Uint8>());
      }
    } finally {
      if (handle != nullptr) _close(handle);
      if (pathPtr != null) _free(pathPtr);
      if (sqlPtr != null) _free(sqlPtr);
      if (db != nullptr) _free(db.cast<Uint8>());
    }
    return rows;
  }

  /// A NUL terminated copy of [value], owned by the caller of SQLite.
  Pointer<Uint8>? _string(String value) {
    final bytes = utf8.encode(value);
    final ptr = _malloc(bytes.length + 1);
    if (ptr == nullptr) return null;
    final view = ptr.asTypedList(bytes.length + 1);
    view.setRange(0, bytes.length, bytes);
    view[bytes.length] = 0;
    return ptr;
  }

  String _readString(Pointer<Uint8> ptr) {
    if (ptr == nullptr) return '';
    final bytes = <int>[];
    for (var i = 0; i < _maxCString; i++) {
      final byte = ptr[i];
      if (byte == 0) break;
      bytes.add(byte);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }
}

/// Games and their category names; both sides are filtered so the INNER JOIN
/// cannot hand back a null in the first place.
const String _categoryQuery =
    'SELECT games.slug, categories.name FROM games '
    'INNER JOIN games_categories '
    'ON games.id = games_categories.game_id '
    'INNER JOIN categories ON categories.id = '
    'games_categories.category_id '
    'WHERE games.slug IS NOT NULL AND categories.name IS NOT NULL';

/// Games Lutris has kept but marked as no longer installed.
const String _uninstalledQuery =
    'SELECT games.slug FROM games '
    'WHERE games.installed = 0 AND games.slug IS NOT NULL';
