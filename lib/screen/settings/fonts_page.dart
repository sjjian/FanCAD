import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/l10n.dart';
import '../../models/fonts.dart';
import '../../services/font_paths.dart';
import '../../services/fonts.dart';
import '../../services/platform_host.dart';
import '../../services/shx_fonts.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// Settings page for the SHX font sources.
///
/// A source is a folder on disk. Discovered and manually added folders are
/// shown in a flat list, and the dot on a row selects the one folder that is
/// synced into the FanCAD font library. The folder picker, the shell actions
/// and the discovery probe come from providers, so a widget test can swap in
/// fakes and stay off the real desktop.
class FontsPage extends ConsumerStatefulWidget {
  const FontsPage({super.key});

  @override
  ConsumerState<FontsPage> createState() => _FontsPageState();
}

class _FontsPageState extends ConsumerState<FontsPage> {
  bool _busy = false;
  String? _notice;

  FontsNotifier get _fonts => ref.read(fontsNotifierProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Opening the page is what makes the per-folder counts worth the walk;
    // startup and a drawing open never pay for them. Deferred because the
    // counts land on a provider, which must not change mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_fonts.refreshCounts());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tokens = context.tokens;
    final fonts = ref.watch(
      fontsNotifierProvider.select(
        (s) => (
          activeDirectory: s.activeDirectory,
          discoveredDirectories: s.discoveredDirectories,
        ),
      ),
    );
    final status = ref.watch(
      shxFontsNotifierProvider.select(
        (s) => (scanning: s.scanning, warnings: s.warnings),
      ),
    );
    final counts = ref.watch(
      fontSourceCountsProvider.select((s) => s.counts),
    );
    final directories = _allDirectories(
      fonts.discoveredDirectories,
      fonts.activeDirectory,
    );
    final active = fonts.activeDirectory;

    return ListView(
      padding: const EdgeInsets.all(FanCadTokens.space4),
      children: [
        SettingsSection(
          title: l10n.settings_fonts_directories,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (status.scanning || _busy) ...[
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 1.6),
                ),
                const SizedBox(width: FanCadTokens.space1),
              ],
              FanCadIconButton(
                key: const Key('fonts-discover'),
                icon: Icons.wifi_tethering,
                tooltip: l10n.settings_fonts_discover,
                enabled: !_busy,
                onPressed: _discover,
              ),
              FanCadIconButton(
                key: const Key('fonts-manual'),
                icon: Icons.add,
                tooltip: l10n.settings_fonts_manual,
                enabled: !_busy,
                onPressed: _addFolder,
              ),
              FanCadIconButton(
                key: const Key('fonts-clear'),
                icon: Icons.delete_sweep_outlined,
                tooltip: l10n.settings_fonts_clear,
                destructive: true,
                enabled: !_busy && active != null,
                onPressed: _clear,
              ),
            ],
          ),
          children: [
            if (directories.isEmpty)
              Text(
                l10n.settings_fonts_empty,
                key: const Key('fonts-empty'),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
            for (final path in directories)
              _FontSourceCard(
                path: path,
                active: active != null && sameFontPath(active, path),
                count: counts[path],
                busy: _busy,
                onUse: () => _useSource(path),
                onOpen: () => _reveal(path),
              ),
            if (_notice != null)
              Text(
                _notice!,
                key: const Key('fonts-notice'),
                style: tokens.labelStyle.copyWith(color: tokens.textMuted),
              ),
            for (final warning in status.warnings)
              Text(
                shxFontWarningText(warning, l10n),
                style: tokens.labelStyle.copyWith(color: tokens.textFaint),
              ),
          ],
        ),
      ],
    );
  }

  List<String> _allDirectories(
    List<String> discoveredDirectories,
    String? activeDirectory,
  ) {
    final result = <String>[...discoveredDirectories];
    if (activeDirectory != null &&
        !result.any((item) => sameFontPath(item, activeDirectory))) {
      result.add(activeDirectory);
    }
    return result;
  }

  Future<void> _useSource(String path) async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _fonts.useDirectory(path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addFolder() async {
    final path = await ref.read(platformHostProvider).pickDirectory();
    if (path == null || path.trim().isEmpty || !mounted) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _fonts.addDirectory(path);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Forgets every folder and empties the font library.
  ///
  /// Only after an explicit confirmation: a mis-click would drop the source
  /// folder and every copied face, and the drawing would quietly change font.
  Future<void> _clear() async {
    final l10n = context.l10n;
    final tokens = context.tokens;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (context) => AlertDialog(
        key: const Key('fonts-clear-dialog'),
        title: Text(l10n.settings_fonts_clear_title),
        content: Text(l10n.settings_fonts_clear_body),
        actions: [
          TextButton(
            key: const Key('fonts-clear-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const Key('fonts-clear-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: tokens.danger,
              foregroundColor: tokens.accentText,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.settings_fonts_clear_action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _fonts.reset();
      if (mounted) setState(() => _notice = l10n.settings_fonts_cleared);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discover() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final candidates = await _fonts.discoverCandidates(refresh: true);
      final added = candidates.isEmpty
          ? 0
          : await _fonts.addDiscoveredDirectories(candidates);
      if (!mounted) return;
      setState(() {
        _notice = added == 0
            ? l10n.settings_fonts_discover_none
            : l10n.settings_fonts_discover_done(added);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reveal(String path) async {
    try {
      await ref.read(platformHostProvider).revealDirectory(path);
    } catch (_) {
      // A desktop without a file-manager opener is not worth a dialog.
    }
  }

}

class _FontSourceCard extends StatelessWidget {
  const _FontSourceCard({
    required this.path,
    required this.active,
    required this.count,
    required this.busy,
    required this.onUse,
    required this.onOpen,
  });

  final String path;
  final bool active;
  final int? count;
  final bool busy;
  final VoidCallback onUse;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final title = count == null
        ? shxFontFolderName(path)
        : '${shxFontFolderName(path)} ($count)';
    return Container(
      key: Key('fonts-source-$path'),
      padding: const EdgeInsets.fromLTRB(
        FanCadTokens.space3,
        FanCadTokens.space2,
        FanCadTokens.space1,
        FanCadTokens.space2,
      ),
      decoration: BoxDecoration(
        color: tokens.surfaceRaised,
        borderRadius: BorderRadius.circular(FanCadTokens.radius),
        border: Border.all(
          color: active ? tokens.accent : tokens.borderStrong,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: tokens.bodyStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  shxFontShortPath(path),
                  style: tokens.labelStyle.copyWith(color: tokens.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: FanCadTokens.space2),
          if (active)
            // A dot is a status light, not an action: no hover, no tap target.
            SizedBox(
              key: Key('fonts-source-active-$path'),
              width: 28,
              height: 28,
              child: Center(
                child: FanCadDot(
                  color: tokens.success,
                  tooltip: l10n.settings_fonts_in_use,
                ),
              ),
            )
          else
            FanCadIconButton(
              key: Key('fonts-source-use-$path'),
              icon: Icons.radio_button_unchecked,
              tooltip: l10n.settings_fonts_use,
              enabled: !busy,
              onPressed: onUse,
            ),
          FanCadIconButton(
            key: Key('fonts-source-open-$path'),
            icon: Icons.folder_open_outlined,
            tooltip: l10n.settings_fonts_open_folder,
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

/// A scan warning in the user's language.
///
/// Top-level so a test can check both locales without building a page.
String shxFontWarningText(ShxFontWarningModel warning, AppLocalizations l10n) {
  return switch (warning.kind) {
    ShxFontWarningKind.tooManyEntries => l10n.settings_fonts_warning_too_many(
      shxFontShortPath(warning.path),
      warning.limit,
    ),
    ShxFontWarningKind.tooLarge => l10n.settings_fonts_warning_too_large(
      p.basename(warning.path),
    ),
  };
}
