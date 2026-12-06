import 'dart:async';
import 'dart:io';

import 'package:fancad_extension/fancad_extension.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../commands/extension/paths.dart';
import '../../l10n/l10n.dart';
import '../../services/extension.dart';
import '../../services/workspace.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import '../workspace/reveal_path.dart';
import 'extension_editor.dart';

/// Saved extensions. One row is one `.js` file. Tapping the row opens it. The
/// configure menu enables, disables, or deletes it. A disabled extension stays in
/// the list and leaves the command line. The last failure stays on the row
/// until the next run.
class ExtensionsPanel extends ConsumerStatefulWidget {
  const ExtensionsPanel({super.key, required this.workspace});

  final Workspace workspace;

  @override
  ConsumerState<ExtensionsPanel> createState() => _ExtensionsPanelState();
}

class _ExtensionsPanelState extends ConsumerState<ExtensionsPanel> {
  List<({String name, String? description, String? error, bool enabled})>
  _entries = const [];

  /// Why the last list, create or delete failed. The rows stay as they were.
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_reload());
    });
  }

  Future<void> _reload() async {
    final result = await widget.workspace.runHeadless('extensions.list');
    if (!mounted) return;
    if (!result.isOk) {
      final error = context.l10n.extension_list_failed(result.message);
      setState(() => _error = error);
      return;
    }
    final raw = result.data?['extensions'];
    final scripts =
        <({String name, String? description, String? error, bool enabled})>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) continue;
        final name = item['name'];
        if (name is! String || name.isEmpty) continue;
        scripts.add((
          name: name,
          description: _text(item['description']),
          error: _text(item['error']),
          enabled: item['enabled'] != false,
        ));
      }
    }
    setState(() {
      _entries = scripts;
      _error = null;
    });
  }

  String? _text(Object? value) {
    if (value is! String || value.trim().isEmpty) return null;
    return value;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(extensionNotifierProvider.select((model) => model.epoch), (
      _,
      _,
    ) {
      unawaited(_reload());
    });
    final directory = ref.watch(
      extensionNotifierProvider.select((model) => model.directory),
    );
    final available = directory.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          title: context.l10n.extensions,
          actions: [
            FanCadIconButton(
              icon: Icons.folder_open_outlined,
              size: PanelHeader.actionSize,
              iconSize: PanelHeader.compactActionIconSize,
              tooltip: available
                  ? context.l10n.open_extensions_folder
                  : context.l10n.extensions_unavailable,
              enabled: available,
              onPressed: available
                  ? () => _openExtensionsFolder(
                      widget.workspace,
                      directory,
                      context.l10n,
                    )
                  : null,
            ),
            FanCadIconButton(
              icon: Icons.add,
              size: PanelHeader.actionSize,
              iconSize: PanelHeader.actionIconSize,
              tooltip: available
                  ? context.l10n.new_extension
                  : context.l10n.extensions_unavailable,
              enabled: available,
              onPressed: available ? () => unawaited(_create()) : null,
            ),
          ],
        ),
        if (_error != null)
          Padding(
            key: const Key('extensions-error'),
            padding: const EdgeInsets.symmetric(
              horizontal: FanCadTokens.space3,
              vertical: FanCadTokens.space1,
            ),
            child: Text(
              _error!,
              style: context.tokens.labelStyle.copyWith(
                color: context.tokens.danger,
              ),
            ),
          ),
        Expanded(
          child: !available
              ? FanCadEmpty(
                  message: context.l10n.extensions_unavailable,
                  icon: Icons.folder_off_outlined,
                )
              : _entries.isEmpty
              ? FanCadEmpty(
                  message: context.l10n.no_extensions,
                  icon: Icons.extension_outlined,
                  actionLabel: context.l10n.new_extension,
                  onAction: () => unawaited(_create()),
                )
              : ListView.builder(
                  itemCount: _entries.length,
                  itemBuilder: (context, index) {
                    final script = _entries[index];
                    return _ExtensionRow(
                      name: script.name,
                      description: script.description,
                      error: script.error,
                      enabled: script.enabled,
                      path: resolveInside(directory, '${script.name}.js')?.path,
                      onOpen: () => unawaited(_edit(script.name)),
                      onRun: script.enabled
                          ? () => unawaited(
                              widget.workspace.run('extension.${script.name}'),
                            )
                          : null,
                      onEnable: (enabled) => ref
                          .read(extensionNotifierProvider.notifier)
                          .setEnabled(script.name, enabled),
                      onReveal: () => _reveal(directory, script.name),
                      onCopyPath: () => _copyPath(directory, script.name),
                      onDelete: () => unawaited(_delete(script.name)),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _create() async {
    final raw = await _askName(context);
    if (raw == null || raw.trim().isEmpty || !mounted) return;
    final name = extensionStem(raw) ?? raw.trim();
    final l10n = context.l10n;
    if (_entries.any((entry) => entry.name == name)) {
      setState(() => _error = l10n.extension_exists(name));
      return;
    }
    final result = await widget.workspace.run(
      'extensions.write',
      args: {'name': name, 'content': extensionTemplate},
    );
    if (!mounted) return;
    if (!result.isOk) {
      setState(
        () => _error = l10n.extension_create_failed(name, result.message),
      );
      return;
    }
    setState(() => _error = null);
    await _edit(name);
  }

  Future<void> _delete(String name) async {
    final l10n = context.l10n;
    final result = await widget.workspace.run(
      'extensions.delete',
      args: {'name': name},
    );
    if (!mounted || result.isOk) return;
    setState(() => _error = l10n.extension_delete_failed(name, result.message));
  }

  Future<void> _edit(String name) async {
    await showExtensionEditor(context, name: name, workspace: widget.workspace);
  }

  void _reveal(String directory, String name) {
    final file = resolveInside(directory, '$name.js');
    if (file == null) return;
    unawaited(revealPathOnDisk(file.path));
  }

  void _copyPath(String directory, String name) {
    final file = resolveInside(directory, '$name.js');
    if (file == null) return;
    Clipboard.setData(ClipboardData(text: file.path));
    widget.workspace.notify(context.l10n.copied_text(file.path));
  }
}

enum _ExtensionMenuAction { run, enable, disable, reveal, copyPath, delete }

class _ExtensionRow extends StatelessWidget {
  const _ExtensionRow({
    required this.name,
    required this.description,
    required this.error,
    required this.enabled,
    required this.path,
    required this.onOpen,
    required this.onRun,
    required this.onEnable,
    required this.onReveal,
    required this.onCopyPath,
    required this.onDelete,
  });

  final String name;
  final String? description;
  final String? error;
  final bool enabled;
  final String? path;
  final VoidCallback onOpen;
  final VoidCallback? onRun;
  final ValueChanged<bool> onEnable;
  final VoidCallback onReveal;
  final VoidCallback onCopyPath;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final titleColor = enabled ? tokens.text : tokens.textMuted;
    return FanCadFocusable(
      onActivate: onOpen,
      mouseCursor: SystemMouseCursors.click,
      debugLabel: 'extension-row',
      builder: (context, hovered, focused) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(
            color: hovered ? tokens.hover : Colors.transparent,
            border: focused
                ? Border.all(color: tokens.focusRing, width: 2)
                : Border(bottom: BorderSide(color: tokens.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            FanCadTokens.space3,
            FanCadTokens.space2,
            FanCadTokens.space2,
            FanCadTokens.space2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: tokens.bodyStyle.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: titleColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!enabled) ...[
                      const SizedBox(height: FanCadTokens.space1),
                      Text(l10n.extension_disabled, style: tokens.labelStyle),
                    ],
                    if (description != null) ...[
                      const SizedBox(height: FanCadTokens.space1),
                      Text(
                        description!,
                        style: tokens.labelStyle.copyWith(color: titleColor),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: FanCadTokens.space1),
                      Text(
                        error!,
                        style: tokens.labelStyle.copyWith(color: tokens.danger),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              PanelMoreButton<_ExtensionMenuAction>(
                key: Key('extension-more-$name'),
                tooltip: l10n.more_actions,
                actions: [
                  PanelMenuAction(
                    value: _ExtensionMenuAction.run,
                    label: l10n.run_extension,
                    icon: Icons.play_arrow_outlined,
                    enabled: onRun != null,
                    disabledReason: onRun == null
                        ? l10n.extension_disabled
                        : null,
                  ),
                  if (enabled)
                    PanelMenuAction(
                      value: _ExtensionMenuAction.disable,
                      label: l10n.disable_extension,
                      icon: Icons.pause_outlined,
                    )
                  else
                    PanelMenuAction(
                      value: _ExtensionMenuAction.enable,
                      label: l10n.enable_extension,
                      icon: Icons.play_arrow_outlined,
                    ),
                  PanelMenuAction(
                    value: _ExtensionMenuAction.reveal,
                    label: l10n.reveal_in_folder,
                    icon: Icons.folder_open_outlined,
                    enabled: path != null,
                    disabledReason: path == null
                        ? l10n.path_unavailable_reason
                        : null,
                  ),
                  PanelMenuAction(
                    value: _ExtensionMenuAction.copyPath,
                    label: l10n.copy_path,
                    icon: Icons.copy_outlined,
                    enabled: path != null,
                    disabledReason: path == null
                        ? l10n.path_unavailable_reason
                        : null,
                  ),
                  PanelMenuAction(
                    value: _ExtensionMenuAction.delete,
                    label: l10n.delete_extension,
                    icon: Icons.delete_outline,
                    danger: true,
                  ),
                ],
                onSelected: (action) {
                  switch (action) {
                    case _ExtensionMenuAction.run:
                      onRun?.call();
                    case _ExtensionMenuAction.enable:
                      onEnable(true);
                    case _ExtensionMenuAction.disable:
                      onEnable(false);
                    case _ExtensionMenuAction.reveal:
                      onReveal();
                    case _ExtensionMenuAction.copyPath:
                      onCopyPath();
                    case _ExtensionMenuAction.delete:
                      onDelete();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _askName(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => const _NameDialog(),
  );
}

/// Owns its field controller, so the field outlives the dialog's exit
/// animation instead of rebuilding with a disposed controller.
class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.tokens.surfaceOverlay,
      title: Text(context.l10n.new_extension),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          hintText: context.l10n.prompt_extension_name,
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(context.l10n.save),
        ),
      ],
    );
  }
}

Future<void> _openExtensionsFolder(
  Workspace workspace,
  String path,
  AppLocalizations l10n,
) async {
  try {
    await Directory(path).create(recursive: true);
    if (Platform.isMacOS) {
      await Process.start('open', [path]);
    } else if (Platform.isWindows) {
      await Process.start('explorer', [path]);
    } else {
      await Process.start('xdg-open', [path]);
    }
  } catch (error) {
    workspace.notify(l10n.could_not_open(path, '$error'), isError: true);
  }
}
