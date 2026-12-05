import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../command_line/palette_frame.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';
import 'reveal_path.dart';

/// A searchable list of every remembered recent drawing.
///
/// The start page only has room for a handful of rows, so the magnifier opens
/// the same palette shell with the whole history, filtered as you type.
class RecentFilesPalette extends StatefulWidget {
  const RecentFilesPalette({
    super.key,
    required this.paths,
    required this.onOpen,
    required this.onDismiss,
  });

  final List<String> paths;
  final ValueChanged<String> onOpen;
  final VoidCallback onDismiss;

  @override
  State<RecentFilesPalette> createState() => _RecentFilesPaletteState();
}

class _RecentFilesPaletteState extends State<RecentFilesPalette> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  int _highlighted = 0;

  static const double _rowHeight = 44;

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<String> _matches() {
    final needle = _query.text.trim().toLowerCase();
    if (needle.isEmpty) return widget.paths;
    return [
      for (final path in widget.paths)
        if (path.toLowerCase().contains(needle)) path,
    ];
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final matches = _matches();
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        widget.onDismiss();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _move(matches, 1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        _move(matches, -1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        if (matches.isNotEmpty) {
          widget.onOpen(matches[_highlighted.clamp(0, matches.length - 1)]);
        }
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _move(List<String> matches, int delta) {
    if (matches.isEmpty) return;
    setState(() {
      _highlighted = (_highlighted + delta).clamp(0, matches.length - 1);
    });
    // Keep the highlighted row on screen; without this, arrowing past the
    // bottom silently moves a selection the user cannot see.
    final target = _highlighted * _rowHeight;
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (target < position.pixels) {
      _scroll.jumpTo(target);
    } else if (target + _rowHeight >
        position.pixels + position.viewportDimension) {
      _scroll.jumpTo(
        (target + _rowHeight - position.viewportDimension).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final matches = _matches();
    final query = _query.text.trim();
    final highlighted = matches.isEmpty
        ? 0
        : _highlighted.clamp(0, matches.length - 1);
    return PaletteFrame(
      onDismiss: widget.onDismiss,
      child: Focus(
        onKeyEvent: _onKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space3,
              ),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: tokens.border)),
              ),
              child: FanCadTextField(
                key: const Key('recent-palette-search'),
                controller: _query,
                focusNode: _focus,
                autofocus: true,
                hintText: l10n.search_recent_files,
                style: tokens.bodyStyle.copyWith(fontSize: 14),
                onChanged: (_) => setState(() => _highlighted = 0),
                suffix: ListenableBuilder(
                  listenable: _query,
                  builder: (context, _) => _query.text.isEmpty
                      ? const SizedBox.shrink()
                      : FanCadIconButton(
                          icon: Icons.close,
                          size: 20,
                          iconSize: FanCadTokens.iconSmall,
                          tooltip: l10n.clear_search,
                          onPressed: () {
                            _query.clear();
                            setState(() => _highlighted = 0);
                          },
                        ),
                ),
                prefix: Padding(
                  padding: const EdgeInsets.only(right: FanCadTokens.space2),
                  child: Icon(Icons.search, size: 16, color: tokens.textMuted),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 396),
              child: matches.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FanCadTokens.space3,
                        vertical: FanCadTokens.space5,
                      ),
                      child: Text(
                        query.isEmpty
                            ? l10n.no_recent_files
                            : l10n.no_recent_files_match(query),
                        style: tokens.bodyStyle,
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      shrinkWrap: true,
                      itemExtent: _rowHeight,
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final path = matches[index];
                        return _RecentPaletteRow(
                          path: path,
                          isHighlighted: index == highlighted,
                          onHover: () {
                            if (highlighted == index) return;
                            setState(() => _highlighted = index);
                          },
                          onTap: () => widget.onOpen(path),
                        );
                      },
                    ),
            ),
            Container(
              height: FanCadTokens.statusBarHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space3,
              ),
              decoration: BoxDecoration(
                color: tokens.surfaceRaised,
                border: Border(top: BorderSide(color: tokens.border)),
              ),
              child: Row(
                children: [
                  Text(
                    l10n.recentFileCount(matches.length),
                    style: tokens.labelStyle,
                  ),
                  const Spacer(),
                  Text(l10n.recent_files_hints, style: tokens.labelStyle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentPaletteRow extends StatelessWidget {
  const _RecentPaletteRow({
    required this.path,
    required this.isHighlighted,
    required this.onHover,
    required this.onTap,
  });

  final String path;
  final bool isHighlighted;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    final separator = path.contains(r'\') ? r'\' : '/';
    final parts = path.split(separator);
    final name = parts.isEmpty ? path : parts.last;
    final folder = parts.length > 1
        ? parts.sublist(0, parts.length - 1).join(separator)
        : '';
    final missing = !File(path).existsSync();
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: FanCadRow(
        key: ValueKey('recent-palette-$path'),
        isSelected: isHighlighted,
        onTap: onTap,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: FanCadTokens.space3),
        child: Row(
          children: [
            Icon(
              missing
                  ? Icons.broken_image_outlined
                  : Icons.insert_drive_file_outlined,
              size: FanCadTokens.iconMedium,
              color: missing ? tokens.textFaint : tokens.textMuted,
            ),
            const SizedBox(width: FanCadTokens.space2),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FileName(
                    name: missing ? l10n.missing_folder(name) : name,
                    maxWidth: 260,
                    style: tokens.bodyStyle.copyWith(fontSize: 13),
                  ),
                  Text(
                    folder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.labelStyle.copyWith(fontSize: 10.5),
                  ),
                ],
              ),
            ),
            if (missing)
              Text(
                l10n.missing_file,
                style: tokens.labelStyle.copyWith(color: tokens.textFaint),
              )
            else
              FanCadIconButton(
                key: ValueKey('recent-palette-reveal-$path'),
                icon: Icons.folder_open_outlined,
                size: 20,
                iconSize: FanCadTokens.iconMedium,
                tooltip: l10n.revealInFolder(),
                onPressed: () => revealPathOnDisk(path),
              ),
          ],
        ),
      ),
    );
  }
}
