import 'dart:io';

import 'package:file_selector/file_selector.dart' as picker;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/l10n.dart';
import '../../models/fonts.dart';
import '../../services/fonts.dart';
import '../../services/shx_fonts.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// Settings page for SHX font folders.
///
/// The pickers are injectable so a widget test can point at a temporary folder
/// without a platform dialog.
class FontsPage extends ConsumerStatefulWidget {
  const FontsPage({super.key, this.pickDirectory, this.pickFiles, this.reveal});

  final Future<String?> Function()? pickDirectory;
  final Future<List<String>> Function()? pickFiles;
  final Future<void> Function(String path)? reveal;

  @override
  ConsumerState<FontsPage> createState() => _FontsPageState();
}

class _FontsPageState extends ConsumerState<FontsPage> {
  bool _detecting = false;
  bool _showSearchOrder = false;
  List<String>? _detected;
  String? _notice;
  bool _busy = false;

  FontsNotifier get _fonts => ref.read(fontsNotifierProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    final fonts = ref.watch(fontsNotifierProvider);
    final status = ref.watch(shxFontsNotifierProvider);
    ShxFontDirectoryModel? imported;
    for (final dir in status.directories) {
      if (dir.origin == ShxFontOrigin.imported) {
        imported = dir;
        break;
      }
    }

    return ListView(
      padding: const EdgeInsets.all(FanCadTokens.space4),
      children: [
        Text(
          l10n.settings_fonts_intro,
          style: tokens.labelStyle.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: FanCadTokens.space4),
        SettingsSection(
          title: l10n.settings_fonts_directories,
          children: [
            if (fonts.shxDirectories.isEmpty)
              Text(
                l10n.settings_fonts_empty,
                key: const Key('fonts-empty'),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              )
            else
              for (var i = 0; i < fonts.shxDirectories.length; i++)
                _DirectoryRow(
                  key: Key('fonts-dir-${fonts.shxDirectories[i]}'),
                  path: fonts.shxDirectories[i],
                  status: _statusOf(status, fonts.shxDirectories[i]),
                  editable: true,
                  onMoveUp: i == 0 ? null : () => _fonts.moveDirectory(i, -1),
                  onMoveDown: i == fonts.shxDirectories.length - 1
                      ? null
                      : () => _fonts.moveDirectory(i, 1),
                  onRemove: () =>
                      _fonts.removeDirectory(fonts.shxDirectories[i]),
                  removeTooltip: l10n.settings_fonts_remove,
                  moveUpTooltip: l10n.settings_fonts_move_up,
                  moveDownTooltip: l10n.settings_fonts_move_down,
                ),
            Wrap(
              spacing: FanCadTokens.space1,
              children: [
                FanCadTextButton(
                  key: const Key('fonts-add'),
                  label: l10n.settings_fonts_add,
                  onPressed: _addFolder,
                  enabled: !_busy,
                ),
                FanCadTextButton(
                  key: const Key('fonts-import'),
                  label: l10n.settings_fonts_import,
                  onPressed: _importFiles,
                  enabled: !_busy,
                ),
                FanCadTextButton(
                  key: const Key('fonts-rescan'),
                  label: l10n.settings_fonts_rescan,
                  onPressed: _rescan,
                  enabled: !_busy,
                ),
              ],
            ),
            if (_notice != null)
              Text(
                _notice!,
                key: const Key('fonts-notice'),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
          ],
        ),
        if (imported != null) ...[
          const SizedBox(height: FanCadTokens.space4),
          SettingsSection(
            title: l10n.settings_fonts_imported,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FanCadTextButton(
                  label: l10n.settings_fonts_open_folder,
                  onPressed: () => _reveal(imported!.path),
                ),
                FanCadTextButton(
                  key: const Key('fonts-clear-imported'),
                  label: l10n.settings_fonts_clear_imported,
                  onPressed: _clearImported,
                  enabled: !_busy,
                ),
              ],
            ),
            children: [
              _DirectoryRow(
                path: imported.path,
                status: imported,
                editable: false,
                removeTooltip: '',
                moveUpTooltip: '',
                moveDownTooltip: '',
              ),
            ],
          ),
        ],
        const SizedBox(height: FanCadTokens.space4),
        SettingsSection(
          title: l10n.settings_fonts_detected_title,
          children: [
            SettingsToggle(
              key: const Key('fonts-auto'),
              label: l10n.settings_fonts_auto,
              value: fonts.detectInstalled,
              onChanged: (value) => _fonts.setDetectInstalled(value: value),
              description: l10n.settings_fonts_detect_hint,
            ),
            Row(
              children: [
                FanCadTextButton(
                  key: const Key('fonts-detect'),
                  label: _detecting
                      ? l10n.settings_fonts_detecting
                      : l10n.settings_fonts_detect,
                  onPressed: _detect,
                  enabled: !_detecting,
                ),
              ],
            ),
            if (_detected != null && _detected!.isEmpty)
              Text(
                l10n.settings_fonts_detect_none,
                key: const Key('fonts-detect-none'),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
            for (final path in _detected ?? const <String>[])
              _DetectedRow(
                key: Key('fonts-detected-$path'),
                path: path,
                status: _statusOf(status, path),
                onAdd: () => _addDetected(path),
              ),
          ],
        ),
        const SizedBox(height: FanCadTokens.space4),
        SettingsSection(
          title: l10n.settings_fonts_status,
          children: [
            Text(
              status.scanning
                  ? l10n.settings_fonts_scanning
                  : l10n.settings_fonts_loaded(status.loadedFamilies),
              key: const Key('fonts-loaded'),
              style: tokens.bodyStyle,
            ),
            if (status.missingMainFonts.isNotEmpty) ...[
              Text(
                l10n.settings_fonts_missing_main(
                  status.missingMainFonts.join(', '),
                ),
                key: const Key('fonts-missing'),
                style: tokens.labelStyle.copyWith(color: tokens.warning),
              ),
              Text(
                l10n.settings_fonts_missing_hint,
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
            ],
            if (status.missingBigFonts.isNotEmpty)
              Text(
                l10n.settings_fonts_missing_big(
                  status.missingBigFonts.join(', '),
                ),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
            for (final warning in status.warnings)
              Text(
                warning,
                style: tokens.labelStyle.copyWith(color: tokens.textFaint),
              ),
            FanCadTextButton(
              key: const Key('fonts-search-order-toggle'),
              label: l10n.settings_fonts_search_order,
              onPressed: () =>
                  setState(() => _showSearchOrder = !_showSearchOrder),
            ),
            if (_showSearchOrder)
              for (final dir in status.directories)
                _SearchOrderRow(
                  key: Key('fonts-order-${dir.path}'),
                  directory: dir,
                ),
          ],
        ),
      ],
    );
  }

  Future<void> _addFolder() async {
    final l10n = context.l10n;
    final path = await (widget.pickDirectory ?? _pickDirectory)();
    if (path == null || path.trim().isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final added = await _fonts.addDirectory(path);
      if (!mounted) return;
      setState(() {
        final resolved = _samePath(path, added);
        _notice = resolved ? null : l10n.settings_fonts_added_resolved(added);
        _detected = [
          for (final item in _detected ?? const <String>[])
            if (!_samePath(item, added)) item,
        ];
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importFiles() async {
    final paths = await (widget.pickFiles ?? _pickFiles)();
    if (paths.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final copied = await _fonts.importFiles(paths);
      if (copied == 0 && mounted) {
        setState(() => _notice = context.l10n.settings_fonts_dir_empty);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rescan() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _fonts.reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _detect() async {
    setState(() {
      _detecting = true;
      _detected = null;
    });
    try {
      final found = await _fonts.detectInstalled();
      if (mounted) setState(() => _detected = found);
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  Future<void> _addDetected(String path) async {
    setState(() => _busy = true);
    try {
      await _fonts.addDirectory(path);
      if (mounted) {
        setState(() {
          _detected = [
            for (final item in _detected ?? const <String>[])
              if (!_samePath(item, path)) item,
          ];
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearImported() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.settings_fonts_imported),
        content: Text(l10n.settings_fonts_clear_imported),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.settings_fonts_clear_imported),
          ),
        ],
      ),
    );
    if (confirmed == true) await _fonts.clearImported();
  }

  Future<void> _reveal(String path) async {
    final reveal = widget.reveal ?? _revealInFileManager;
    await reveal(path);
  }

  static Future<String?> _pickDirectory() => picker.getDirectoryPath();

  static Future<List<String>> _pickFiles() async {
    const group = picker.XTypeGroup(label: 'SHX fonts', extensions: ['shx']);
    final files = await picker.openFiles(acceptedTypeGroups: const [group]);
    return [for (final file in files) file.path];
  }

  static Future<void> _revealInFileManager(String path) async {
    final target = Directory(path);
    if (!target.existsSync()) {
      try {
        await target.create(recursive: true);
      } on FileSystemException {
        return;
      }
    }
    if (Platform.isMacOS) {
      await Process.run('open', [path]);
    } else if (Platform.isWindows) {
      await Process.run('explorer', [path]);
    } else {
      await Process.run('xdg-open', [path]);
    }
  }

  static ShxFontDirectoryModel? _statusOf(ShxFontsModel status, String path) {
    for (final dir in status.directories) {
      if (_samePath(dir.path, path)) return dir;
    }
    return null;
  }

  static bool _samePath(String a, String b) {
    final left = p.normalize(a.trim());
    final right = p.normalize(b.trim());
    if (Platform.isWindows || Platform.isMacOS) {
      return left.toLowerCase() == right.toLowerCase();
    }
    return left == right;
  }
}

class _DirectoryRow extends StatelessWidget {
  const _DirectoryRow({
    super.key,
    required this.path,
    required this.status,
    required this.editable,
    required this.removeTooltip,
    required this.moveUpTooltip,
    required this.moveDownTooltip,
    this.onRemove,
    this.onMoveUp,
    this.onMoveDown,
  });

  final String path;
  final ShxFontDirectoryModel? status;
  final bool editable;
  final String removeTooltip;
  final String moveUpTooltip;
  final String moveDownTooltip;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final details = _statusLabel(status, l10n);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        FanCadTokens.space1,
        FanCadTokens.space1,
        FanCadTokens.space1,
        FanCadTokens.space1,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        borderRadius: BorderRadius.circular(FanCadTokens.radius),
        border: Border.all(color: tokens.borderMuted),
      ),
      child: Row(
        children: [
          if (editable) ...[
            FanCadIconButton(
              key: Key('fonts-up-$path'),
              icon: Icons.keyboard_arrow_up,
              iconSize: FanCadTokens.iconSmall,
              tooltip: moveUpTooltip,
              enabled: onMoveUp != null,
              onPressed: onMoveUp,
            ),
            FanCadIconButton(
              key: Key('fonts-down-$path'),
              icon: Icons.keyboard_arrow_down,
              iconSize: FanCadTokens.iconSmall,
              tooltip: moveDownTooltip,
              enabled: onMoveDown != null,
              onPressed: onMoveDown,
            ),
          ],
          const SizedBox(width: FanCadTokens.space1),
          Expanded(
            child: Tooltip(
              message: path,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _folderName(path),
                    style: tokens.bodyStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _shortPath(path),
                    style: tokens.labelStyle.copyWith(color: tokens.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          if (details != null)
            Text(
              details,
              style: tokens.labelStyle.copyWith(
                color: status?.status == ShxDirectoryStatus.ready
                    ? tokens.textMuted
                    : tokens.warning,
              ),
            ),
          if (editable)
            FanCadIconButton(
              key: Key('fonts-remove-$path'),
              icon: Icons.delete_outline,
              iconSize: FanCadTokens.iconSmall,
              tooltip: removeTooltip,
              destructive: true,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _DetectedRow extends StatelessWidget {
  const _DetectedRow({
    super.key,
    required this.path,
    required this.status,
    required this.onAdd,
  });

  final String path;
  final ShxFontDirectoryModel? status;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final details = _statusLabel(status, l10n);
    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: path,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _folderName(path),
                  style: tokens.bodyStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  _shortPath(path),
                  style: tokens.labelStyle.copyWith(color: tokens.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
        if (details != null)
          Text(
            details,
            style: tokens.labelStyle.copyWith(color: tokens.textMuted),
          ),
        FanCadTextButton(label: l10n.settings_fonts_add_one, onPressed: onAdd),
      ],
    );
  }
}

class _SearchOrderRow extends StatelessWidget {
  const _SearchOrderRow({super.key, required this.directory});

  final ShxFontDirectoryModel directory;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final details = _statusLabel(directory, l10n);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              _originLabel(directory.origin, l10n),
              style: tokens.labelStyle.copyWith(color: tokens.textFaint),
            ),
          ),
          Expanded(
            child: Tooltip(
              message: directory.path,
              child: Text(
                _shortPath(directory.path),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (details != null)
            Text(
              details,
              style: tokens.labelStyle.copyWith(
                color: directory.status == ShxDirectoryStatus.ready
                    ? tokens.textMuted
                    : tokens.warning,
              ),
            ),
        ],
      ),
    );
  }
}

String? _statusLabel(ShxFontDirectoryModel? status, AppLocalizations l10n) {
  if (status == null) return null;
  return switch (status.status) {
    ShxDirectoryStatus.ready => l10n.settings_fonts_font_count(
      status.fontCount,
    ),
    ShxDirectoryStatus.empty => l10n.settings_fonts_dir_empty,
    ShxDirectoryStatus.missing => l10n.settings_fonts_dir_missing,
    ShxDirectoryStatus.unreadable => l10n.settings_fonts_dir_unreadable,
  };
}

String _originLabel(ShxFontOrigin origin, AppLocalizations l10n) {
  return switch (origin) {
    ShxFontOrigin.drawing => l10n.settings_fonts_origin_drawing,
    ShxFontOrigin.imported => l10n.settings_fonts_origin_imported,
    ShxFontOrigin.user => l10n.settings_fonts_origin_user,
    ShxFontOrigin.detected => l10n.settings_fonts_origin_detected,
    ShxFontOrigin.environment => l10n.settings_fonts_origin_environment,
  };
}

String _folderName(String path) {
  final name = p.basename(path);
  final parent = p.basename(p.dirname(path));
  if (name.isEmpty) return path;
  if (parent.isEmpty || parent == path) return name;
  return '$parent/$name';
}

String _shortPath(String path) {
  final home =
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'] ?? '';
  if (home.isNotEmpty && path.startsWith(home)) {
    return '~${path.substring(home.length)}';
  }
  return path;
}
