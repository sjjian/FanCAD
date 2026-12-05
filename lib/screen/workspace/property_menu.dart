import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../widgets/tokens.dart';
import '../widgets/widgets.dart';

/// One selectable value in a property popup.
class PropertyMenuOption<T> {
  const PropertyMenuOption({
    required this.value,
    required this.label,
    this.key,
    this.leading,
    this.checked = false,
    this.enabled = true,
  });

  final T value;
  final String label;
  final Key? key;
  final Widget? leading;
  final bool checked;
  final bool enabled;
}

/// A titled group in a property popup.
class PropertyMenuSection<T> {
  const PropertyMenuSection({required this.options, this.title});

  final String? title;
  final List<PropertyMenuOption<T>> options;
}

/// Opens a property flyout beside the row at [anchorContext].
///
/// The menu starts just right of the row, level with its top edge, like a
/// submenu. Placement slides the panel back inside the window when a short
/// sidebar would push it off the bottom.
Future<T?> showPropertyFlyout<T>(
  BuildContext anchorContext, {
  required List<PopupMenuEntry<T>> items,
  double? width,
  double minWidth = 190,
  double maxWidth = 220,
}) async {
  final box = anchorContext.findRenderObject();
  final overlay = Overlay.maybeOf(anchorContext)?.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || overlay is! RenderBox) return null;

  const valueInset = FanCadTokens.space3 + PropertyRow.labelWidth;
  final valueWidth = box.size.width - valueInset;
  final menuWidth = width ?? math.min(maxWidth, math.max(minWidth, valueWidth));
  final origin = box.localToGlobal(Offset.zero, ancestor: overlay);
  // A point-like rect marks the flyout origin. Cursor placement then only
  // slides the menu back inside the window on overflow.
  final anchorX = origin.dx + box.size.width + FanCadTokens.space1;
  final anchorY = origin.dy;
  return showFanCadMenu<T>(
    context: anchorContext,
    position: RelativeRect.fromLTRB(anchorX, anchorY, anchorX, anchorY),
    items: items,
    placement: FanCadMenuPlacement.cursor,
    width: menuWidth,
    // The flyout sits on the sidebar, so it takes the sidebar's fill rather
    // than the lighter overlay used by floating chrome.
    color: anchorContext.tokens.surface,
  );
}

/// An anchored, bounded select popup for a property value.
///
/// The menu opens as a flyout beside the clicked row, like a submenu. Long
/// lists get a fixed search field and an internal scroll view, so a drawing
/// with many layers or linetypes never turns the menu into a column as tall as
/// the window.
Future<T?> showPropertyMenu<T>(
  BuildContext anchorContext, {
  required List<PropertyMenuSection<T>> sections,
  bool? searchable,
  double maxHeight = 360,
}) async {
  final box = anchorContext.findRenderObject();
  final overlay = Overlay.maybeOf(anchorContext)?.context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || overlay is! RenderBox) return null;

  final optionCount = sections.fold<int>(
    0,
    (count, section) => count + section.options.length,
  );
  final useSearch = searchable ?? optionCount > 10;
  final rowHeight =
      sections.fold<double>(
        0,
        (height, section) =>
            height +
            section.options.length * 28 +
            (section.title == null ? 0 : 24),
      ) +
      (useSearch ? 40 : 0) +
      8;
  final height = math.min(maxHeight, math.max(96.0, rowHeight));

  final chosen = await showPropertyFlyout<T>(
    anchorContext,
    items: [
      PopupMenuItem<T>(
        enabled: false,
        height: height,
        padding: EdgeInsets.zero,
        child: Builder(
          builder: (menuContext) => SizedBox(
            height: height,
            child: _PropertyMenuPanel<T>(
              sections: sections,
              searchable: useSearch,
              onSelected: (value) => Navigator.of(menuContext).pop(value),
            ),
          ),
        ),
      ),
    ],
  );
  return chosen;
}

class _PropertyMenuPanel<T> extends StatefulWidget {
  const _PropertyMenuPanel({
    required this.sections,
    required this.searchable,
    required this.onSelected,
  });

  final List<PropertyMenuSection<T>> sections;
  final bool searchable;
  final ValueChanged<T> onSelected;

  @override
  State<_PropertyMenuPanel<T>> createState() => _PropertyMenuPanelState<T>();
}

class _PropertyMenuPanelState<T> extends State<_PropertyMenuPanel<T>> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final needle = _query.text.trim().toLowerCase();
    final entries = <Object>[];
    for (final section in widget.sections) {
      final matching = needle.isEmpty
          ? section.options
          : [
              for (final option in section.options)
                if (option.label.toLowerCase().contains(needle)) option,
            ];
      if (matching.isEmpty) continue;
      if (section.title != null) entries.add(section.title!);
      entries.addAll(matching);
    }
    return Column(
      children: [
        if (widget.searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FanCadTokens.space2,
              FanCadTokens.space1,
              FanCadTokens.space2,
              FanCadTokens.space1,
            ),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(
                horizontal: FanCadTokens.space2,
              ),
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border.all(color: tokens.border),
                borderRadius: BorderRadius.circular(FanCadTokens.radiusSmall),
              ),
              child: FanCadTextField(
                key: const Key('property-menu-search'),
                controller: _query,
                autofocus: true,
                hintText: context.l10n.search_options,
                style: tokens.bodyStyle,
                onChanged: (_) => setState(() {}),
                prefix: Padding(
                  padding: const EdgeInsets.only(right: FanCadTokens.space1),
                  child: Icon(
                    Icons.search,
                    size: FanCadTokens.iconSmall,
                    color: tokens.textFaint,
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Text(
                    context.l10n.no_options_match,
                    style: tokens.labelStyle,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    vertical: FanCadTokens.space1,
                  ),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    if (entry is String) {
                      return SizedBox(
                        height: 24,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: FanCadTokens.space2,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(entry, style: tokens.sectionTitleStyle),
                          ),
                        ),
                      );
                    }
                    final option = entry as PropertyMenuOption<T>;
                    return FanCadRow(
                      key: option.key,
                      isSelected: option.checked,
                      height: 28,
                      onTap: option.enabled
                          ? () => widget.onSelected(option.value)
                          : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: FanCadTokens.space2,
                      ),
                      child: Row(
                        children: [
                          if (option.leading != null) ...[
                            SizedBox(width: 18, child: option.leading),
                            const SizedBox(width: FanCadTokens.space2),
                          ],
                          Expanded(
                            child: Text(
                              option.label,
                              style: tokens.bodyStyle.copyWith(
                                color: option.enabled
                                    ? tokens.text
                                    : tokens.textFaint,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (option.checked)
                            Icon(
                              Icons.check,
                              size: FanCadTokens.iconSmall,
                              color: tokens.accent,
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
