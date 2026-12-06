import '../../widgets/interaction/command_interaction_widget.dart';
import '../../../services/command/command_session.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../../l10n/l10n.dart';
import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

class AttachInteraction extends CommandInteractionWidget {
  const AttachInteraction(super.session, super.tools);

  @override
  CommandInteractionState<AttachInteraction> createState() => _AttachInteractionState();
}

class _AttachInteractionState extends CommandInteractionState<AttachInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'path') return const CommandStep.skip();
    return stepOf(prompts.text(prompt: prompts.l10n.prompt_drawing_to_attach));
  }
}

class MviewInteraction extends CommandInteractionWidget {
  const MviewInteraction(super.session, super.tools);

  @override
  CommandInteractionState<MviewInteraction> createState() => _MviewInteractionState();
}

class _MviewInteractionState extends CommandInteractionState<MviewInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'corner1':
        return stepOf(prompts.point(prompt: prompts.l10n.prompt_specify_first_corner));
      case 'corner2':
        final first = values.value<Vec2>('corner1');
        if (first == null) return const CommandStep.cancel();
        return stepOf(prompts.point(
          prompt: prompts.l10n.prompt_specify_opposite_corner,
          anchor: first,
          preview: (cursor) => [OverlayRect(first, cursor)],
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

/// A layout name: the current paper tab when that is known, otherwise typed.
class _LayoutNameInteraction extends CommandInteractionWidget {
  const _LayoutNameInteraction(super.session, super.tools, this.promptOf);

  final String Function(AppLocalizations l10n) promptOf;

  @override
  CommandInteractionState<_LayoutNameInteraction> createState() =>
      _LayoutNameInteractionState();
}

class _LayoutNameInteractionState
    extends CommandInteractionState<_LayoutNameInteraction> {
  @override
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) {
    if (decl.name != 'name') return Future.value(const CommandStep.skip());
    final document = prompts.session.document;
    if (!document.activeLayout.isModelSpace) {
      return Future.value(
        StepBuilder(
          widget.session.spec,
          decl,
        ).add(document.activeLayoutName).build(),
      );
    }
    return stepOf(prompts.text(prompt: widget.promptOf(prompts.l10n)));
  }
}

class LayoutCopyInteraction extends _LayoutNameInteraction {
  const LayoutCopyInteraction(CommandSession session, InteractionTools tools)
    : super(session, tools, _copyPrompt);

  static String _copyPrompt(AppLocalizations l10n) =>
      l10n.prompt_layout_to_copy;
}

class LayoutDeleteInteraction extends _LayoutNameInteraction {
  const LayoutDeleteInteraction(CommandSession session, InteractionTools tools)
    : super(session, tools, _deletePrompt);

  static String _deletePrompt(AppLocalizations l10n) =>
      l10n.prompt_layout_to_delete;
}

class LayoutOrderInteraction extends _LayoutNameInteraction {
  const LayoutOrderInteraction(CommandSession session, InteractionTools tools)
    : super(session, tools, _movePrompt);

  static String _movePrompt(AppLocalizations l10n) =>
      l10n.prompt_layout_to_move;
}

class VplayerInteraction extends CommandInteractionWidget {
  const VplayerInteraction(super.session, super.tools);

  @override
  CommandInteractionState<VplayerInteraction> createState() => _VplayerInteractionState();
}

class _VplayerInteractionState extends CommandInteractionState<VplayerInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'index':
        return _viewportIndex(
          widget.session.spec,
          decl,
          values,
          prompts,
        );
      case 'layers':
        return stepOf(prompts.text(prompt: prompts.l10n.prompt_enter_layer_names));
      default:
        return const CommandStep.skip();
    }
  }
}

class VpscaleInteraction extends CommandInteractionWidget {
  const VpscaleInteraction(super.session, super.tools);

  @override
  CommandInteractionState<VpscaleInteraction> createState() => _VpscaleInteractionState();
}

class _VpscaleInteractionState extends CommandInteractionState<VpscaleInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'index':
        return _viewportIndex(
          widget.session.spec,
          decl,
          values,
          prompts,
        );
      case 'scale':
        if (values.value<bool>('fit') ?? false) return const CommandStep.skip();
        final index = values.value<int>('index') ?? 0;
        final layout = prompts.session.document.activeLayout;
        final viewport = index < layout.viewports.length
            ? layout.viewports[index]
            : null;
        return stepOf(prompts.number(
          prompt: prompts.l10n.prompt_viewport_scale,
          defaultValue: viewport?.scale ?? 1,
        ));
      default:
        return const CommandStep.skip();
    }
  }
}

Future<CommandStep> _viewportIndex(
  CommandSpec spec,
  InputDecl decl,
  CommandRun values,
  InteractionTools prompts,
) async {
  final layout = prompts.session.document.activeLayout;
  final selected = prompts.session.selection.viewportIndices;
  if (selected.length == 1) {
    return StepBuilder(spec, decl).add(selected.single).build();
  }
  if (layout.viewports.length == 1) {
    return StepBuilder(spec, decl).add(0).build();
  }
  final point = await prompts.point(
    prompt: prompts.l10n.prompt_select_viewport,
  );
  if (point == null) return const CommandStep.cancel();
  for (var i = layout.viewports.length - 1; i >= 0; i--) {
    if (layout.viewports[i].paperBounds.containsPoint(point.x, point.y)) {
      return StepBuilder(spec, decl).add(i).build();
    }
  }
  return const CommandStep.cancel();
}

/// Prompts for the viewport only when the selection and the sheet leave the
/// choice open; the other fields stay caller-supplied defaults.
class ViewportIndexInteraction extends CommandInteractionWidget {
  const ViewportIndexInteraction(super.session, super.tools);

  @override
  CommandInteractionState<ViewportIndexInteraction> createState() => _ViewportIndexInteractionState();
}

class _ViewportIndexInteractionState extends CommandInteractionState<ViewportIndexInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    if (decl.name != 'index') return const CommandStep.skip();
    return _viewportIndex(
          widget.session.spec,
          decl,
          values,
          prompts,
        );
  }
}
