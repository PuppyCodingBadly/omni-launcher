import '../config.dart';
import '../model/game.dart';
import '../util/files.dart';
import 'appimage.dart';
import 'bottles.dart';
import 'desktop.dart';
import 'epic.dart';
import 'faugus.dart';
import 'flatpak.dart';
import 'heroic.dart';
import 'lutris.dart';
import 'manual.dart';
import 'prism.dart';
import 'source.dart';
import 'steam.dart';
import 'steam_shortcuts.dart';

/// Every source, in UI order.
List<GameSource> buildSources() => [
  ManualSource(),
  SteamSource(),
  FlatpakSource(),
  AppImageSource(),
  HeroicSource(),
  EpicSource(),
  LutrisSource(),
  FaugusSource(),
  PrismSource(),
  BottlesSource(),
  DesktopSource(),
];

/// Identity of the underlying game, when a source can name it.
///
/// A `.desktop` shortcut for a Steam game and the Steam manifest describe the
/// same game; the same goes for a desktop entry that wraps an AppImage.
String? dedupeKey(Game game) {
  final explicit = game.extra['dedupe'];
  if (explicit is String && explicit.isNotEmpty) return explicit;
  if (game.source == SourceKind.steam) return 'steam:${game.key}';
  if (game.source == SourceKind.appimage) return 'path:${game.key}';
  return null;
}

List<Game> sortGames(Iterable<Game> games) {
  final sorted = games.toList();
  sorted.sort((a, b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.source.index.compareTo(b.source.index);
  });
  return sorted;
}

/// Give every game the name the user picked for it, when there is one.
///
/// [games] must already be de-duplicated and sorted: renaming afterwards means
/// an override can neither merge two games nor decide which of them wins, and
/// the library keeps the order it had before the rename. The game keeps its
/// `id`, `key`, `command` and `extra`, so everything keyed by identity - hidden
/// games, pinned artwork, the playtime log - follows the game across a rename.
List<Game> applyNameOverrides(List<Game> games, Map<String, String> overrides) {
  if (overrides.isEmpty) return games;
  final renamed = <Game>[];
  for (final game in games) {
    final name = overrides[game.id];
    renamed.add(
      name == null || name.trim().isEmpty ? game : game.copyWith(name: name),
    );
  }
  return renamed;
}

/// [games] that still have what they were installed into.
///
/// A store's records outlive an uninstall — Lutris keeps a game's YAML, a
/// Steam library can sit on a drive that is not plugged in — so the scan keeps
/// only the entries whose install location is there. It runs per source and
/// before de-duplication, so a stale record cannot take a game from a live one
/// in another source that would have been skipped as a duplicate.
///
/// Steam's `files missing` is the exception: its manifest still says installed
/// and the panel sends the user to Steam to repair it, so dropping the entry
/// would hide the problem rather than the game.
Future<List<Game>> _stillInstalled(List<Game> games) async {
  final installed = <Game>[];
  for (final game in games) {
    final path = game.path;
    // Only an absolute host path can be checked: a path relative to a Wine
    // prefix (Bottles, Faugus) says nothing about the host it runs on.
    if (game.broken ||
        path == null ||
        !path.startsWith('/') ||
        await pathExists(path)) {
      installed.add(game);
    }
  }
  return installed;
}

/// Prefer Steam for games that are also a Steam non-Steam shortcut.
///
/// A shortcut gives the game Steam Input, the overlay and the play-time
/// tracking, which is why RetroDECK is added to Steam in the first place. The
/// flatpak key is the strongest match (`FlatpakAppID` in the shortcut); a name
/// match covers flatpak games without one. A visible shortcut always beats a
/// hidden one.
Future<List<Game>> preferSteamShortcuts(
  List<Game> games,
  List<SteamShortcut> shortcuts,
) async {
  if (shortcuts.isEmpty) return games;
  final byFlatpak = <String, SteamShortcut>{};
  final byName = <String, SteamShortcut>{};
  for (final shortcut in shortcuts) {
    final flatpakId = shortcut.flatpakAppId;
    if (flatpakId != null && flatpakId.isNotEmpty) {
      final current = byFlatpak[flatpakId];
      if (current == null || (current.hidden && !shortcut.hidden)) {
        byFlatpak[flatpakId] = shortcut;
      }
    }
    final key = shortcut.name.trim().toLowerCase();
    if (key.isEmpty) continue;
    final current = byName[key];
    if (current == null || (current.hidden && !shortcut.hidden)) {
      byName[key] = shortcut;
    }
  }

  final result = <Game>[];
  List<String>? prefix;
  for (final game in games) {
    final nameKey = game.name.trim().toLowerCase();
    SteamShortcut? shortcut;
    if (game.source == SourceKind.flatpak) {
      shortcut = byFlatpak[game.key];
      if (shortcut == null) {
        final candidate = byName[nameKey];
        // A shortcut that names a different flatpak app is not a name match
        // for this game; its exact `FlatpakAppID` match must stay available
        // for the game it actually belongs to. A purely name-only shortcut
        // is consumed once applied: two flatpak games can share a display
        // name, and the shortcut must not take over both.
        if (candidate != null &&
            (candidate.flatpakAppId == null ||
                candidate.flatpakAppId!.isEmpty)) {
          shortcut = byName.remove(nameKey);
        }
      }
    } else {
      // A bare name match is only safe for flatpak games: two unrelated games
      // can share a display name, and swapping the wrong one's command for
      // `steam -applaunch` would launch a different game entirely. Anything
      // else must also sit where the shortcut points (RetroDECK-style, where
      // the file Steam launches is the install this source found).
      final candidate = byName[nameKey];
      if (candidate != null && _sharesInstallPath(candidate.exe, game.path)) {
        shortcut = candidate;
      }
    }
    if (shortcut == null) {
      result.add(game);
      continue;
    }
    result.add(
      Game(
        id: game.id,
        key: game.key,
        name: game.name,
        source: game.source,
        // The prefix is resolved once for all matched shortcuts; each match
        // only appends its own appid.
        command: [...prefix ??= await steamLaunchPrefix(), '${shortcut.appId}'],
        cwd: game.cwd,
        icon: game.icon,
        iconIsName: game.iconIsName,
        cover: game.cover,
        path: game.path,
        subtitle: game.subtitle,
        extra: {
          ...game.extra,
          'steamShortcut': shortcut.appId,
          'launchedViaSteam': true,
        },
      ),
    );
  }
  return result;
}

/// True when [exe] and [installPath] name the same file or one sits inside
/// the other, compared on path-segment boundaries.
bool _sharesInstallPath(String? exe, String? installPath) {
  if (exe == null || installPath == null) return false;
  String normalize(String path) => path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  final a = normalize(exe.trim());
  final b = normalize(installPath.trim());
  if (a.isEmpty || b.isEmpty) return false;
  return a == b || a.startsWith('$b/') || b.startsWith('$a/');
}

/// Scan every (or the given) source; de-duplicate by game id and identity.
///
/// [sources] replaces [buildSources], which lets a caller scan a fixed set of
/// sources instead of the ones installed on this machine. [shortcuts] replaces
/// the Steam shortcuts read from disk.
Future<List<Game>> discoverAll(
  AppConfig cfg, {
  Set<SourceKind>? only,
  List<GameSource>? sources,
  List<SteamShortcut>? shortcuts,
  void Function(SourceKind kind, Object error)? onError,
}) async {
  final selected = [
    for (final source in sources ?? buildSources())
      if (only == null || only.contains(source.kind)) source,
  ];
  // Independent sources scan concurrently; a failing source reports through
  // [onError] and yields nothing, and merging still happens in source order.
  final results = await Future.wait([
    for (final source in selected)
      () async {
        try {
          return await _stillInstalled(await source.discover(cfg));
        } catch (error) {
          onError?.call(source.kind, error);
          return const <Game>[];
        }
      }(),
  ]);
  final found = <String, Game>{};
  final identities = <String, String>{};
  for (final games in results) {
    for (final game in games) {
      if (found.containsKey(game.id)) continue;
      final identity = dedupeKey(game);
      if (identity != null && identities.containsKey(identity)) continue;
      if (identity != null) identities[identity] = game.id;
      found[game.id] = game;
    }
  }
  final sorted = applyNameOverrides(sortGames(found.values), cfg.nameOverrides);
  return preferSteamShortcuts(sorted, shortcuts ?? await readSteamShortcuts());
}
