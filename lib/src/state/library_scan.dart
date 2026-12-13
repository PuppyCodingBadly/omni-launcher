import '../config.dart';
import '../model/game.dart';
import '../sources/registry.dart';
import '../sources/source.dart';

/// The result of asking every configured source for its current games.
class LibraryScan {
  const LibraryScan({required this.games, required this.errors});

  final List<Game> games;
  final List<String> errors;
}

/// Runs source discovery independently of the controller's UI and persistence
/// responsibilities. A broken source is recorded while the remaining sources
/// still contribute their results.
Future<LibraryScan> scanLibrary(
  AppConfig config, {
  List<GameSource>? sources,
}) async {
  final errors = <String>[];
  final games = await discoverAll(
    config,
    sources: sources,
    onError: (kind, error) => errors.add('${kind.label}: $error'),
  );
  return LibraryScan(games: games, errors: errors);
}
