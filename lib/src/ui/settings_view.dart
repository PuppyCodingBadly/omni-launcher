import 'package:flutter/material.dart';

import '../config.dart';
import '../model/game.dart';
import '../paths.dart';
import '../plugins/bundled.dart';
import '../plugins/catalog.dart' as catalogue;
import '../plugins/plugin.dart';
import '../state/library_controller.dart';
import '../util/shell.dart';
import 'accent_colors.dart';
import 'theme.dart';

/// Add a game by hand (name + command + optional folder).
Future<ManualEntry?> showAddGameDialog(BuildContext context) {
  final nameController = TextEditingController();
  final commandController = TextEditingController();
  final cwdController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  return showDialog<ManualEntry>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: context.palette.surface,
      title: const Text('Add a game by hand'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'A name is required'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: commandController,
                decoration: const InputDecoration(
                  labelText: 'Launch command',
                  hintText: 'flatpak run com.example.Game',
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'A command is required'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: cwdController,
                decoration: const InputDecoration(
                  labelText: 'Working folder (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!(formKey.currentState?.validate() ?? false)) return;
            final cwd = cwdController.text.trim();
            Navigator.of(context).pop(
              ManualEntry(
                name: nameController.text.trim(),
                command: splitShellWords(commandController.text.trim()),
                cwd: cwd.isEmpty ? null : cwd,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    ),
    // The fields' controllers live exactly as long as the dialog, however
    // it closes: Add, Cancel or a tap on the barrier.
  ).whenComplete(() {
    nameController.dispose();
    commandController.dispose();
    cwdController.dispose();
  });
}

/// Settings: appearance, AppImage folders, cover fetching, hidden games, paths.
class SettingsView extends StatelessWidget {
  const SettingsView({super.key, required this.controller});

  final LibraryController controller;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      // The switches and lists below read the config, so they have to follow it.
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final config = controller.config;
          // Excluded entries have no tile to sort them, so Settings orders
          // them by the name it shows.
          final excluded = config.scanExcluded.entries.toList()
            ..sort(
              (a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()),
            );
          // The launcher clients the library holds, plus one whose setting
          // outlived its games: a switch that is not shown cannot be turned
          // off. Direct sources (AppImage, flatpak, desktop entries) have no
          // launcher window to close and are not offered.
          final launchers = <SourceKind>{
            for (final game in controller.games)
              if (game.source.isLauncher) game.source,
            for (final id in config.closeWithGame) ?SourceKind.byId(id),
          }.toList()..sort((a, b) => a.index.compareTo(b.index));
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 20, 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          icon: const Icon(Icons.arrow_back, size: 18),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Settings',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: palette.line),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(28, 16, 28, 40),
                      children: [
                        _section(context, 'Appearance'),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SegmentedButton<AppThemeMode>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: AppThemeMode.system,
                                label: Text('System'),
                              ),
                              ButtonSegment(
                                value: AppThemeMode.dark,
                                label: Text('Dark'),
                              ),
                              ButtonSegment(
                                value: AppThemeMode.light,
                                label: Text('Light'),
                              ),
                            ],
                            selected: {config.themeMode},
                            onSelectionChanged: (selection) =>
                                controller.setThemeMode(selection.first),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Appearance: ${config.themeMode.label}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: palette.textDim),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _AccentRow(
                          selected: config.accent,
                          onChanged: controller.setAccentColor,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Accent: ${config.accent.label}',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: palette.textDim),
                          ),
                        ),
                        const SizedBox(height: 24),
                        _section(context, 'Library'),
                        SwitchListTile(
                          value: config.showHidden,
                          onChanged: (_) => controller.toggleShowHidden(),
                          title: const Text('Show hidden games'),
                          subtitle: Text('${controller.hiddenCount} hidden'),
                          contentPadding: EdgeInsets.zero,
                        ),
                        SwitchListTile(
                          value: config.coverFetch,
                          onChanged: controller.setCoverFetch,
                          title: const Text('Download Steam cover art'),
                          subtitle: const Text(
                            'Portrait capsules are fetched once into the cache folder',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: controller.rescan,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Rescan library'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final entry = await showAddGameDialog(context);
                                if (entry != null) {
                                  await controller.addManual(
                                    entry.name,
                                    entry.command,
                                    cwd: entry.cwd,
                                  );
                                }
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('Add game by hand'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _section(context, 'Excluded from scan'),
                        if (config.scanExcluded.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Nothing is excluded. An entry\'s actions menu can '
                              'leave it out of every scan.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: palette.textDim),
                            ),
                          ),
                        for (final entry in excluded)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.filter_alt_off_outlined,
                              size: 18,
                              color: palette.textDim,
                            ),
                            title: Text(entry.value),
                            subtitle: Text(entry.key),
                            trailing: IconButton(
                              tooltip: 'Include in scan again',
                              icon: const Icon(Icons.restore, size: 18),
                              onPressed: () =>
                                  controller.includeInScan(entry.key),
                            ),
                          ),
                        const SizedBox(height: 24),
                        _section(context, 'Launchers'),
                        if (launchers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'No games from a launcher yet, so there is nothing to '
                              'close.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: palette.textDim),
                            ),
                          ),
                        for (final source in launchers)
                          SwitchListTile(
                            value: config.closesWithGame(source),
                            onChanged: (value) =>
                                controller.setCloseWithGame(source, value),
                            title: Text(source.label),
                            subtitle: const Text(
                              'Close it once the game it started exits',
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        const SizedBox(height: 24),
                        _section(context, 'Window'),
                        SwitchListTile(
                          value: config.minimizeOnLaunch,
                          onChanged: controller.setMinimizeOnLaunch,
                          title: const Text(
                            'Hide the launcher while a game runs',
                          ),
                          subtitle: const Text(
                            'It comes back when the game exits',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        SwitchListTile(
                          value: config.trayIcon,
                          onChanged: controller.setTrayIcon,
                          title: const Text('Show a tray icon'),
                          subtitle: const Text(
                            'Brings the window back; needs a desktop with tray support',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                        const SizedBox(height: 24),
                        _section(context, 'Artwork'),
                        _SteamGridDbSection(controller: controller),
                        const SizedBox(height: 24),
                        _section(context, 'AppImage folders'),
                        for (final dir in config.appimageDirs)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.folder_outlined,
                              size: 18,
                              color: palette.textDim,
                            ),
                            title: SelectableText(
                              dir,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.close, size: 16),
                              onPressed: () => controller.setAppimageDirs([
                                ...config.appimageDirs.where(
                                  (entry) => entry != dir,
                                ),
                              ]),
                            ),
                          ),
                        _AddFolderField(
                          onAdd: (value) => controller.setAppimageDirs([
                            ...config.appimageDirs,
                            value,
                          ]),
                        ),
                        const SizedBox(height: 24),
                        _section(context, 'Hand added games'),
                        if (config.manual.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Nothing added by hand yet.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: palette.textDim),
                            ),
                          ),
                        for (final entry in config.manual)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.sports_esports_outlined,
                              size: 18,
                              color: palette.textDim,
                            ),
                            title: Text(entry.name),
                            subtitle: Text(entry.command.join(' ')),
                            trailing: IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.delete_outline, size: 16),
                              onPressed: () =>
                                  controller.removeManual(entry.name),
                            ),
                          ),
                        const SizedBox(height: 24),
                        _section(context, 'Plugins'),
                        _PluginStore(controller: controller),
                        const SizedBox(height: 24),
                        _section(context, 'Files'),
                        _pathTile('Config', AppPaths.configFile),
                        _pathTile('Cache', AppPaths.cacheFile),
                        _pathTile('Launch log', AppPaths.launchLog),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

/// A read-only path with its label.
Widget _pathTile(String label, String path) => ListTile(
  contentPadding: EdgeInsets.zero,
  title: Text(label),
  subtitle: SelectableText(path, style: const TextStyle(fontSize: 12)),
);

/// The plugin store: what the catalogue offers, what is installed, and the
/// buttons for both.
class _PluginStore extends StatefulWidget {
  const _PluginStore({required this.controller});

  final LibraryController controller;

  @override
  State<_PluginStore> createState() => _PluginStoreState();
}

class _PluginStoreState extends State<_PluginStore> {
  @override
  void initState() {
    super.initState();
    // The store is the point of the section, so the list is read the first time
    // it is shown rather than waiting to be asked. The folder is also read
    // again here, since a plugin may have been dropped in from outside.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final controller = widget.controller;
      if (controller.catalog.isEmpty &&
          !controller.catalogLoading &&
          controller.catalogFailure == null) {
        controller.refreshCatalog();
      }
      controller.reloadPlugins();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = context.palette;
    final installed = {
      for (final plugin in controller.plugins) plugin.id: plugin,
    };
    final listed = {for (final entry in controller.catalog) entry.id};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: controller.catalogLoading
                ? null
                : () => controller.refreshCatalog(),
            icon: controller.catalogLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_download_outlined, size: 18),
            label: const Text('Refresh the list'),
          ),
        ),
        if (controller.catalogFailure case final failure?)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 16, color: palette.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    failure,
                    style: TextStyle(fontSize: 12.5, color: palette.warning),
                  ),
                ),
              ],
            ),
          ),
        if (controller.catalog.isEmpty && !controller.catalogLoading)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Nothing listed yet. Plugins are read from the launcher\'s own '
              'repository; you can also drop a folder with a plugin.json in it '
              'into the folder below.',
              style: TextStyle(fontSize: 12.5, color: palette.textDim),
            ),
          ),
        for (final entry in controller.catalog)
          _CatalogRow(
            controller: controller,
            entry: entry,
            installed: installed[entry.id],
          ),
        for (final plugin in controller.plugins)
          if (!listed.contains(plugin.id))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.extension_outlined, color: palette.textDim),
              title: Text(plugin.name),
              subtitle: Text(
                isBundledPlugin(plugin.id)
                    ? 'Ships with the launcher'
                    : 'Installed here, and not in the list',
                style: TextStyle(fontSize: 12.5, color: palette.textDim),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PermissionsButton(controller: controller, plugin: plugin),
                  if (!isBundledPlugin(plugin.id))
                    _RemoveButton(controller: controller, plugin: plugin),
                ],
              ),
            ),
        _pathTile('Plugins folder', controller.pluginDir),
      ],
    );
  }
}

/// One plugin the catalogue offers, with the one button it needs.
class _CatalogRow extends StatelessWidget {
  const _CatalogRow({
    required this.controller,
    required this.entry,
    this.installed,
  });

  final LibraryController controller;
  final catalogue.PluginEntry entry;

  /// The same plugin in the plugin folder, when it is there.
  final Plugin? installed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final busy = controller.isPluginBusy(entry.id);
    final current = installed;
    final newer = current != null && entry.version > current.version;
    final subtitle = [
      if (entry.description.isNotEmpty) entry.description,
      [
        if (entry.author.isNotEmpty) 'by ${entry.author}',
        if (entry.version > 0) 'version ${entry.version}',
      ].join(' · '),
      if (isBundledPlugin(entry.id)) 'Ships with the launcher',
    ].where((line) => line.isNotEmpty).join('\n');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(Icons.extension, color: palette.textDim),
      title: Text(entry.name),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12.5, color: palette.textDim),
      ),
      trailing: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (current == null)
                  FilledButton(
                    onPressed: () => _confirmInstall(context),
                    child: const Text('Install'),
                  )
                else ...[
                  _PermissionsButton(controller: controller, plugin: current),
                  if (newer)
                    FilledButton(
                      onPressed: () => controller.installPlugin(entry),
                      child: const Text('Update'),
                    ),
                  // A plugin that ships with the launcher would only come back,
                  // so there is nothing to remove.
                  if (!isBundledPlugin(entry.id))
                    _RemoveButton(controller: controller, plugin: current),
                ],
              ],
            ),
    );
  }

  /// Ask before installing.
  ///
  /// A store plugin is code that runs unsandboxed on the host, so the first
  /// install is never one-click. Updates keep [controller.installPlugin]
  /// directly: the trust decision was made when the plugin was installed.
  Future<void> _confirmInstall(BuildContext context) async {
    final details = [
      if (entry.description.isNotEmpty) entry.description,
      [
        if (entry.author.isNotEmpty) 'by ${entry.author}',
        if (entry.version > 0) 'version ${entry.version}',
      ].join(' · '),
    ].where((line) => line.isNotEmpty).join('\n');
    final install = await showDialog<bool>(
      context: context,
      builder: (context) {
        final palette = context.palette;
        return AlertDialog(
          backgroundColor: palette.surface,
          title: Text('Install ${entry.name}?'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (details.isNotEmpty) ...[
                  Text(
                    details,
                    style: TextStyle(fontSize: 12.5, color: palette.textDim),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Plugins run as programs on this computer, outside the '
                  'flatpak sandbox, with the same access to your files as '
                  'you. Install only plugins you trust.',
                  style: TextStyle(fontSize: 12.5, color: palette.warning),
                ),
                const SizedBox(height: 10),
                Text(
                  'Its actions and launch hooks stay off until you allow them '
                  'from its shield button in this list.',
                  style: TextStyle(fontSize: 12.5, color: palette.textDim),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Install'),
            ),
          ],
        );
      },
    );
    if (install ?? false) {
      await controller.installPlugin(entry);
    }
  }
}

/// What an installed plugin declared it may do, and what the user allows.
class _PermissionsButton extends StatelessWidget {
  const _PermissionsButton({required this.controller, required this.plugin});

  final LibraryController controller;
  final Plugin plugin;

  @override
  Widget build(BuildContext context) {
    if (plugin.capabilities.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Permissions for ${plugin.name}',
      icon: const Icon(Icons.shield_outlined, size: 18),
      onPressed: () => showPluginPermissionsDialog(
        context,
        controller: controller,
        plugin: plugin,
      ),
    );
  }
}

/// Let the user allow or refuse each capability [plugin] declared.
Future<void> showPluginPermissionsDialog(
  BuildContext context, {
  required LibraryController controller,
  required Plugin plugin,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final palette = context.palette;
      return AlertDialog(
        backgroundColor: palette.surface,
        title: Text('Permissions: ${plugin.name}'),
        // A plugin can declare many capabilities, actions and hooks: the
        // dialog keeps a bounded height and scrolls so the list cannot push
        // the title and buttons off the screen.
        content: SizedBox(
          width: 480,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A plugin runs as you, outside the sandbox. It is only '
                      'called for what is allowed here.',
                      style: TextStyle(fontSize: 12.5, color: palette.textDim),
                    ),
                    const SizedBox(height: 8),
                    for (final capability in plugin.capabilities)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: controller.pluginGranted(plugin, capability),
                        onChanged: (value) => controller.setPluginGrant(
                          plugin,
                          capability,
                          value ?? false,
                        ),
                        title: Text(capability.label),
                        subtitle: _capabilityDetail(capability),
                      ),
                    if (plugin.actions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Actions: ${plugin.actions.map((action) => action.name).join(', ')}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.textDim,
                        ),
                      ),
                    ],
                    if (plugin.hooks.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Hooks: ${plugin.hooks.map((hook) => hook.label).join(', ')}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.textDim,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );
}

Widget? _capabilityDetail(PluginCapability capability) => switch (capability) {
  PluginCapability.lookup => const Text('An answer shown for a game'),
  PluginCapability.actions => const Text('Buttons in the game panel'),
  PluginCapability.hooks => const Text('Run before and after a launch'),
};

/// The button that takes an installed plugin away, after asking.
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.controller, required this.plugin});

  final LibraryController controller;
  final Plugin plugin;

  @override
  Widget build(BuildContext context) {
    if (controller.isPluginBusy(plugin.id)) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return IconButton(
      tooltip: 'Remove ${plugin.name}',
      icon: const Icon(Icons.delete_outline, size: 18),
      onPressed: () => _confirm(context),
    );
  }

  Future<void> _confirm(BuildContext context) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: Text('Remove ${plugin.name}?'),
        content: Text('Its folder is deleted from ${controller.pluginDir}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (remove ?? false) await controller.removePlugin(plugin);
  }
}

/// The accent choices, as a row of circles; the active one is ringed and ticked.
class _AccentRow extends StatelessWidget {
  const _AccentRow({required this.selected, required this.onChanged});

  final AppAccent selected;
  final ValueChanged<AppAccent> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final accent in AppAccent.values)
          Tooltip(
            message: accent.label,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => onChanged(accent),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: accent.color,
                  shape: BoxShape.circle,
                  // The ring is the page's own text colour, so it reads in both
                  // modes; the idle outline keeps pale accents off the page.
                  border: Border.all(
                    color: accent == selected ? palette.text : palette.line,
                    width: accent == selected ? 2 : 1,
                  ),
                ),
                child: accent == selected
                    ? Icon(
                        Icons.check,
                        size: 13,
                        color: AppPalette.forMode(
                          brightness,
                          accent.color,
                        ).onAccent,
                      )
                    : null,
              ),
            ),
          ),
      ],
    );
  }
}

/// SteamGridDB key + automatic fetching.
class _SteamGridDbSection extends StatefulWidget {
  const _SteamGridDbSection({required this.controller});

  final LibraryController controller;

  @override
  State<_SteamGridDbSection> createState() => _SteamGridDbSectionState();
}

class _SteamGridDbSectionState extends State<_SteamGridDbSection> {
  late final TextEditingController _key = TextEditingController(
    text: widget.controller.config.steamgriddbKey,
  );
  bool _checking = false;
  String? _result;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = context.palette;
    final enabled = controller.covers.settings.sgdbEnabled;
    final picked = controller.config.artOverrides.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cover art for the games Steam has none for. Create a key at '
          'steamgriddb.com/profile/preferences/api.',
          style: TextStyle(color: palette.textDim, fontSize: 12.5),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _key,
                obscureText: true,
                decoration: const InputDecoration(
                  hintText: 'SteamGridDB API key',
                ),
                onSubmitted: _save,
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: () => _save(_key.text),
              child: const Text('Save'),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _checking ? null : _test,
              child: _checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Test'),
            ),
          ],
        ),
        if (_result != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _result!,
              style: TextStyle(
                fontSize: 12.5,
                color: _result!.startsWith('Key works')
                    ? palette.accentSoft
                    : palette.warning,
              ),
            ),
          ),
        SwitchListTile(
          value: controller.config.steamgriddbAuto,
          onChanged: enabled ? controller.setSteamgriddbAuto : null,
          title: const Text('Fetch SteamGridDB art automatically'),
          subtitle: const Text(
            'Games without local cover art are matched by Steam app id, then by name',
          ),
          contentPadding: EdgeInsets.zero,
        ),
        if (picked > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '$picked ${picked == 1 ? 'game uses' : 'games use'} picked artwork',
              style: TextStyle(fontSize: 12, color: palette.textDim),
            ),
          ),
      ],
    );
  }

  void _save(String value) {
    widget.controller.setSteamgriddbKey(value);
    setState(() => _result = null);
  }

  Future<void> _test() async {
    setState(() {
      _checking = true;
      _result = null;
    });
    final result = await widget.controller.testSgdbKey(_key.text);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _result = result;
    });
  }
}

class _AddFolderField extends StatefulWidget {
  const _AddFolderField({required this.onAdd});

  final ValueChanged<String> onAdd;

  @override
  State<_AddFolderField> createState() => _AddFolderFieldState();
}

class _AddFolderFieldState extends State<_AddFolderField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              decoration: const InputDecoration(hintText: '~/Games or /opt'),
              onSubmitted: _submit,
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: () => _submit(_controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _submit(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    widget.onAdd(trimmed);
    _controller.clear();
  }
}
