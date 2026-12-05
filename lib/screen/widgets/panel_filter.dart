import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import 'field.dart';
import 'icon_button.dart';
import 'panel.dart';
import 'tokens.dart';

/// The filter bar shared by the layer, block and command panels.
///
/// Escape inside the field is consumed here: it must not clear the text, move
/// focus, or reach the workbench and cancel the running command. The clear
/// button is the only way to empty the field.
class PanelFilterField extends StatefulWidget {
  const PanelFilterField({
    super.key,
    required this.controller,
    required this.hintText,
  });

  final TextEditingController controller;
  final String hintText;

  @override
  State<PanelFilterField> createState() => _PanelFilterFieldState();
}

class _PanelFilterFieldState extends State<PanelFilterField> {
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final l10n = context.l10n;
    return Container(
      height: FanCadTokens.filterBarHeight,
      padding: const EdgeInsets.only(
        left: FanCadTokens.space3,
        right: FanCadTokens.space2,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: Focus(
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: FanCadTextField(
          controller: widget.controller,
          hintText: widget.hintText,
          style: tokens.bodyStyle,
          prefix: Padding(
            padding: const EdgeInsets.only(right: FanCadTokens.space2),
            child: Icon(
              Icons.search,
              size: FanCadTokens.iconSmall,
              color: tokens.textFaint,
            ),
          ),
          suffix: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) => widget.controller.text.isEmpty
                ? const SizedBox.shrink()
                : FanCadIconButton(
                    icon: Icons.close,
                    size: PanelHeader.actionSize,
                    iconSize: FanCadTokens.iconSmall,
                    tooltip: l10n.clear_filter,
                    onPressed: widget.controller.clear,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Owns a panel filter controller and its save-on-change lifecycle.
///
/// The mixin only knows how to read the initial text and where to store it;
/// the panel decides whether that storage is per drawing or global.
mixin PanelFilterState<T extends StatefulWidget> on State<T> {
  late final TextEditingController filterController;

  String loadFilter();

  void storeFilter(String text);

  @override
  void initState() {
    super.initState();
    filterController = TextEditingController(text: loadFilter())
      ..addListener(_saveFilter);
  }

  @override
  void dispose() {
    filterController
      ..removeListener(_saveFilter)
      ..dispose();
    super.dispose();
  }

  void _saveFilter() => storeFilter(filterController.text);
}

/// Splits a filter into case-insensitive tokens that must all match.
List<String> panelFilterTokens(String text) => [
  for (final token in text.trim().toLowerCase().split(RegExp(r'\s+')))
    if (token.isNotEmpty) token,
];

/// True when every token is a substring of at least one field.
///
/// Fields are compared case-insensitively and independently, so a block can
/// match by name on one token and by description on another.
bool panelFilterMatches(String text, Iterable<String> fields) {
  final tokens = panelFilterTokens(text);
  if (tokens.isEmpty) return true;
  final haystack = [for (final field in fields) field.toLowerCase()];
  return tokens.every(
    (token) => haystack.any((field) => field.contains(token)),
  );
}
