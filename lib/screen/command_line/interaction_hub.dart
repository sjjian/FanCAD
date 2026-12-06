import 'package:flutter/material.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../models/command_interaction.dart';
import '../../services/command/interaction.dart';
import '../commands/interaction_input.dart';
import '../commands/interaction_policy.dart';
import '../../services/workspace.dart';

/// The hub surface while a command is asking for a value.
///
/// It replaces the launcher field for the active step. Everything it shows
/// comes from [TabInteraction]; typing only reports the text back.
class InteractionHub extends ConsumerStatefulWidget {
  const InteractionHub({super.key, required this.tabId});

  final String tabId;

  @override
  ConsumerState<InteractionHub> createState() => _InteractionHubState();
}

class _InteractionHubState extends ConsumerState<InteractionHub> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode(debugLabel: 'interaction-hub');
  bool _syncing = false;
  bool _focusedOnce = false;

  @override
  void initState() {
    super.initState();
    _focus.onKeyEvent = _onKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focusedOnce) {
        _focusedOnce = true;
        _focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      ref.read(tabInteractionProvider(widget.tabId).notifier).cancel();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _syncText(InteractionModel? model) {
    final stateText = switch (model) {
      TextInteractionModel(:final text) => text,
      NumberInteractionModel(:final text) => text,
      IntegerInteractionModel(:final text) => text,
      KeywordInteractionModel(:final text) => text,
      ConfirmInteractionModel(:final text) => text,
      _ => '',
    };
    if (_text.text == stateText) return;
    _syncing = true;
    _text.value = TextEditingValue(
      text: stateText,
      selection: TextSelection.collapsed(offset: stateText.length),
    );
    _syncing = false;
  }

  bool _updatesStateText(InteractionModel model) => switch (model) {
    TextInteractionModel() ||
    NumberInteractionModel() ||
    IntegerInteractionModel() ||
    KeywordInteractionModel() ||
    ConfirmInteractionModel() => true,
    _ => false,
  };

  void _changed(InteractionModel model, String value) {
    if (_syncing) return;
    if (_updatesStateText(model)) {
      final input = parseInteractionInput(model, value);
      ref
          .read(tabInteractionProvider(widget.tabId).notifier)
          .updateText(value, canAccept: input.canAccept);
      return;
    }
    setState(() {});
  }

  bool _canSubmit(InteractionModel model, AppLocalizations l10n) {
    final policy = interactionPolicyFor(model.header.commandId);
    final validation = policy?.validate?.call(
      _text.text,
      model.header,
      _context(l10n),
    );
    if (validation != null) return validation.canAccept;
    if (model is PointRunInteractionModel && _text.text.trim().isEmpty) {
      return model.canFinish;
    }
    return parseInteractionInput(model, _text.text).canAccept;
  }

  void _accept(InteractionModel model, AppLocalizations l10n) {
    final notifier = ref.read(tabInteractionProvider(widget.tabId).notifier);
    if (model is PointRunInteractionModel && _text.text.trim().isEmpty) {
      notifier.finish();
      return;
    }
    final policy = interactionPolicyFor(model.header.commandId);
    final validation = policy?.validate?.call(
      _text.text,
      model.header,
      _context(l10n),
    );
    if (validation != null) {
      if (!validation.canAccept) {
        notifier.reject(validation.error ?? 'Invalid value.');
        return;
      }
      notifier.accept(validation.value);
      return;
    }
    final input = parseInteractionInput(model, _text.text);
    if (!input.canAccept) {
      notifier.reject(input.error ?? 'Enter a value.');
      return;
    }
    switch (model) {
      case PointRunInteractionModel():
      case WindowInteractionModel():
        notifier.pick(input.value! as Vec2);
      default:
        notifier.accept(input.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(tabInteractionProvider(widget.tabId));
    ref.listen(tabInteractionProvider(widget.tabId), (_, next) {
      if (mounted) _syncText(next);
    });
    if (model == null) return const SizedBox.shrink();
    final header = interactionHeaderOf(model)!;
    final canType = switch (model) {
      TextInteractionModel() ||
      NumberInteractionModel() ||
      IntegerInteractionModel() ||
      KeywordInteractionModel() ||
      ConfirmInteractionModel() ||
      PointInteractionModel() ||
      DistanceInteractionModel() ||
      AngleInteractionModel() ||
      SelectionInteractionModel() ||
      WindowInteractionModel() ||
      PointRunInteractionModel() => true,
      _ => false,
    };
    final l10n = context.l10n;
    final canSubmit = canType && _canSubmit(model, l10n);
    final candidates = model is TextInteractionModel
        ? model.candidates?.filtered(model.text).take(6).toList() ??
              const <InputCandidate>[]
        : const <InputCandidate>[];
    return Row(
      key: const Key('canvas-interaction-hub'),
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  header.prompt,
                  key: const Key('canvas-interaction-prompt'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              if (canType)
                SizedBox(
                  width: 220,
                  child: TextField(
                    key: const Key('canvas-interaction-field'),
                    controller: _text,
                    focusNode: _focus,
                    autofocus: true,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: _hintFor(model),
                      errorText: header.error,
                    ),
                    onChanged: (value) => _changed(model, value),
                    onSubmitted: (_) => _accept(model, l10n),
                    onEditingComplete: () {},
                  ),
                ),
              if (candidates.isNotEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final candidate in candidates)
                          TextButton(
                            onPressed: () => ref
                                .read(
                                  tabInteractionProvider(widget.tabId).notifier,
                                )
                                .accept(candidate.value),
                            child: Text(candidate.label),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        TextButton(
          key: const Key('canvas-interaction-accept'),
          onPressed: canSubmit ? () => _accept(model, l10n) : null,
          child: Text(context.l10n.accept),
        ),
        TextButton(
          key: const Key('canvas-interaction-cancel'),
          onPressed: () =>
              ref.read(tabInteractionProvider(widget.tabId).notifier).cancel(),
          child: Text(context.l10n.cancel),
        ),
      ],
    );
  }

  InteractionContext _context(AppLocalizations l10n) {
    final workspace = ref.read(workspaceNotifierProvider.notifier);
    final tab = workspace.active;
    return InteractionContext(
      session:
          tab?.session ?? DocumentSession(id: 'none', document: CadDocument()),
      l10n: l10n,
    );
  }

  String? _hintFor(InteractionModel model) => switch (model) {
    PointInteractionModel() => 'x,y',
    DistanceInteractionModel() => 'distance',
    AngleInteractionModel() => 'degrees',
    NumberInteractionModel() => 'number',
    IntegerInteractionModel() => 'whole number',
    ConfirmInteractionModel() => 'Yes / No',
    KeywordInteractionModel(:final header) => header.options.join(' / '),
    SelectionInteractionModel() => 'ids',
    WindowInteractionModel() => 'x,y',
    PointRunInteractionModel() => 'x,y',
    _ => null,
  };
}
