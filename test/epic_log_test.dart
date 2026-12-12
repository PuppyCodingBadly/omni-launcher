import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omni_launcher/src/model/game.dart';
import 'package:omni_launcher/src/util/epic_log.dart';

void main() {
  late Directory dir;
  late File log;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('omni-epic-log');
    log = File('${dir.path}/EpicGamesLauncher_test.log')..writeAsStringSync('');
    EpicGameLog.logDirectoryOverrideForTest = dir.path;
  });

  tearDown(() {
    EpicGameLog.logDirectoryOverrideForTest = null;
    dir.deleteSync(recursive: true);
  });

  const appId = 'fn:item:Demo';

  String transition(String oldState, String newState, {String id = appId}) =>
      '${DateTime.now().toUtc().toIso8601String()} INFO ProductState '
      'transition old_state=$oldState new_state=$newState '
      'category=Library.ProductStateChanged app_id=$id\n';

  test('finds the latest Epic log for a complete Epic identity', () {
    final game = Game(
      id: 'epic:Demo',
      key: 'Demo',
      name: 'Demo',
      source: SourceKind.epic,
      command: const ['xdg-open', 'com.epicgames.launcher://apps/Demo'],
      extra: const {'namespace': 'fn', 'itemId': 'item', 'appName': 'Demo'},
    );

    final follower = EpicGameLog.forGame(game);

    expect(follower?.appId, appId);
    expect(follower?.path, log.path);
    expect(EpicGameLog.forGame(game.copyWith(extra: {'itemId': null})), isNull);
    expect(
      EpicGameLog.forGame(
        Game(
          id: 'steam:1',
          key: '1',
          name: 'Other',
          source: SourceKind.steam,
          command: const ['steam', '-applaunch', '1'],
        ),
      ),
      isNull,
    );
    EpicGameLog.logDirectoryOverrideForTest = '${dir.path}/missing';
    expect(
      EpicGameLog.forGame(game)?.path,
      '${dir.path}/missing/EpicGamesLauncher.log',
    );
  });

  test(
    'Epic log matches the app, waits for a complete line, and follows state',
    () {
      final follower = EpicGameLog(appId: appId, path: log.path);
      log.writeAsStringSync(
        transition('Some(CanLaunch)', 'Running', id: 'other:id'),
      );
      follower.poll();
      expect(follower.state, EpicGameState.starting);

      log.writeAsStringSync(
        '2026-12-12T10:00:00Z DEBUG child_launch pid=4242 '
        'category=Launch.Spawned app_id=$appId\n',
        mode: FileMode.append,
      );
      log.writeAsStringSync(
        transition('Some(CanLaunch)', 'Running').trimRight(),
        mode: FileMode.append,
      );
      follower.poll();
      expect(follower.state, EpicGameState.starting);

      log.writeAsStringSync('\n', mode: FileMode.append);
      follower.poll();
      expect(follower.state, EpicGameState.running);
      expect(follower.pids, {4242});

      log.writeAsStringSync(
        transition('Some(CanLaunch)', 'CanLaunch'),
        mode: FileMode.append,
      );
      follower.poll();
      expect(follower.state, EpicGameState.running);

      log.writeAsStringSync(
        transition('Some(Running)', 'Updating'),
        mode: FileMode.append,
      );
      follower.poll();
      expect(follower.state, EpicGameState.running);

      final ended = DateTime.now().toUtc();
      log.writeAsStringSync(
        '${ended.toIso8601String()} INFO ProductState transition '
        'old_state=Some(Running) new_state=CanLaunch '
        'category=Library.ProductStateChanged app_id=$appId\n',
        mode: FileMode.append,
      );
      follower.poll();
      expect(follower.state, EpicGameState.ended);
      expect(follower.pids, isEmpty);
      expect(follower.endedAt, ended);
    },
  );

  test('seeds the current state from Epic log history', () {
    log.writeAsStringSync(
      '2026-12-12T10:00:00Z DEBUG child_launch pid=4242 '
      'category=Launch.Spawned app_id=$appId\n'
      '${transition('Some(CanLaunch)', 'Running')}',
    );

    final running = EpicGameLog(appId: appId, path: log.path);

    expect(running.state, EpicGameState.running);
    expect(running.pids, {4242});

    log.writeAsStringSync(
      '${transition('Some(CanLaunch)', 'Running')}'
      '${transition('Some(Running)', 'CanLaunch')}',
    );
    final ended = EpicGameLog(appId: appId, path: log.path);
    expect(ended.state, EpicGameState.starting);
    expect(ended.pids, isEmpty);
    expect(ended.endedAt, isNull);
  });

  test('ends a running session if Epic rotates or truncates its log', () {
    final follower = EpicGameLog(appId: appId, path: log.path);
    log.writeAsStringSync(
      transition('Some(CanLaunch)', 'Running'),
      mode: FileMode.append,
    );
    follower.poll();
    expect(follower.state, EpicGameState.running);

    log.writeAsStringSync('');
    follower.poll();
    expect(follower.state, EpicGameState.ended);
    expect(follower.endedAt, isNotNull);

    log.writeAsStringSync(transition('Some(CanLaunch)', 'Running'));
    follower.poll();
    expect(follower.state, EpicGameState.running);

    final rotated = File('${dir.path}/EpicGamesLauncher_rotated.log')
      ..writeAsStringSync(transition('Some(CanLaunch)', 'Running'));
    rotated.setLastModifiedSync(DateTime.now().add(const Duration(seconds: 2)));
    follower.poll();
    expect(follower.state, EpicGameState.running);
  });
}
