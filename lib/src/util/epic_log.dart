import 'dart:convert';
import 'dart:io';

import '../host.dart';
import '../model/game.dart';
import '../sources/epic.dart';

/// Epic's launcher log for a game's product state.
///
/// Epic hand-offs start with `xdg-open`, which exits as soon as it asks the
/// Epic Games Launcher to start the game. The launcher's own log records the
/// matching app moving to `Running` and back to `CanLaunch`, so the short-lived
/// URI handler is not used as the game's lifetime.
class EpicGameLog {
  EpicGameLog({
    required this.appId,
    required this.path,
    this.tailBytes = 256 * 1024,
  }) {
    _currentPath = path;
    _offset = _length();
    _seedFromTail();
  }

  /// Test seam for the Epic log directory.
  static String? logDirectoryOverrideForTest;

  /// Find the log follower for an Epic game. Other sources and incomplete
  /// Epic identities have no log entry to follow.
  static EpicGameLog? forGame(Game game) {
    if (game.source != SourceKind.epic) return null;
    final namespace = game.extra['namespace'];
    final itemId = game.extra['itemId'];
    final appName = game.extra['appName'];
    if (namespace is! String || namespace.isEmpty) return null;
    if (itemId is! String || itemId.isEmpty) return null;
    if (appName is! String || appName.isEmpty) return null;
    final directory =
        logDirectoryOverrideForTest ?? '${Host.dataHome}/$epicDataDir/logs';
    return EpicGameLog(
      appId: '$namespace:$itemId:$appName',
      path: _latestLog(directory) ?? '$directory/EpicGamesLauncher.log',
    );
  }

  /// Epic's app identity, as it appears in its own log.
  final String appId;

  /// Current Epic launcher log file.
  final String path;

  /// How much of the file's end is read to recover the app's previous state.
  final int tailBytes;

  late String _currentPath;
  int _offset = 0;
  String _carry = '';
  EpicGameState _state = EpicGameState.starting;

  /// PIDs Epic reports for this app's current launched process.
  final Set<int> pids = <int>{};

  /// When Epic reported that the app returned to a launchable state.
  DateTime? endedAt;

  EpicGameState get state => _state;

  /// Read log entries appended since this follower was created.
  void start() => poll();

  /// Fold in new state changes, following a newly rotated log if needed.
  void poll() {
    final latest = _latestLog(_directory(path));
    final currentPath = latest ?? path;
    final length = _fileLength(currentPath);
    final changedFile = currentPath != _currentPath;
    final truncated = length < _offset;
    if (changedFile || truncated) {
      _offset = 0;
      _carry = '';
      // A restarted or truncated log cannot confirm that a previously
      // running game is still alive. End its observed session at this poll;
      // if the new log has a fresh Running event below, that starts it again.
      _state = _state == EpicGameState.running
          ? EpicGameState.ended
          : EpicGameState.starting;
      endedAt = _state == EpicGameState.ended ? DateTime.now() : null;
      pids.clear();
      _currentPath = currentPath;
    }
    if (length <= _offset) return;
    final text = _readRange(currentPath, _offset, length);
    _offset = length;
    _apply(_carry + text);
  }

  void _seedFromTail() {
    final length = _length();
    if (length == 0) return;
    final start = length > tailBytes ? length - tailBytes : 0;
    final text = _readRange(_currentPath, start, length);
    if (start > 0) {
      final newline = text.indexOf('\n');
      if (newline < 0) return;
      _apply(text.substring(newline + 1));
    } else {
      _apply(text);
    }
    // A previous end is not the end of a launch we are about to request.
    if (_state == EpicGameState.ended) {
      _state = EpicGameState.starting;
      endedAt = null;
      pids.clear();
    }
  }

  void _apply(String text) {
    final lines = text.split('\n');
    _carry = lines.removeLast();
    for (final line in lines) {
      _applyLine(line);
    }
  }

  void _applyLine(String line) {
    if (!line.contains('app_id=$appId')) return;
    if (line.contains('category=Launch.Spawned')) {
      final pid = _spawnedPid.firstMatch(line)?.group(1);
      if (pid != null) pids.add(int.parse(pid));
      return;
    }
    final transition = _transition.firstMatch(line);
    if (transition == null) return;
    final oldState = transition.group(1)!;
    final newState = transition.group(2)!;
    if (newState == 'Running') {
      _state = EpicGameState.running;
      endedAt = null;
    } else if (newState == 'CanLaunch' &&
        oldState.contains('Running') &&
        _state == EpicGameState.running) {
      _state = EpicGameState.ended;
      endedAt = DateTime.tryParse(line.split(' ').first);
      pids.clear();
    }
  }

  static final RegExp _transition = RegExp(
    r'ProductState transition old_state=(\S+) new_state=(\S+) category=Library\.ProductStateChanged',
  );
  static final RegExp _spawnedPid = RegExp(r'\bpid=(\d+)\b');

  int _length() => _fileLength(path);

  static int _fileLength(String file) {
    try {
      return File(file).lengthSync();
    } on FileSystemException {
      return 0;
    }
  }

  static String _readRange(String file, int start, int end) {
    if (end <= start) return '';
    RandomAccessFile? handle;
    try {
      handle = File(file).openSync();
      handle.setPositionSync(start);
      return utf8.decode(handle.readSync(end - start), allowMalformed: true);
    } on FileSystemException {
      return '';
    } finally {
      handle?.closeSync();
    }
  }

  static String? _latestLog(String directory) {
    try {
      final files =
          Directory(directory)
              .listSync(followLinks: false)
              .whereType<File>()
              .where(
                (file) =>
                    file.uri.pathSegments.last.startsWith(
                      'EpicGamesLauncher_',
                    ) &&
                    file.path.endsWith('.log'),
              )
              .toList()
            ..sort(
              (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
            );
      return files.isEmpty ? null : files.first.path;
    } on FileSystemException {
      return null;
    }
  }

  static String _directory(String file) {
    final slash = file.lastIndexOf('/');
    return slash < 0 ? '.' : file.substring(0, slash);
  }
}

/// What Epic says about one game.
enum EpicGameState { starting, running, ended }
