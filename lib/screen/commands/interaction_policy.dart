import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../l10n/l10n.dart';
import '../../models/command_interaction.dart';

/// The drawing the policy reads candidates, filters and defaults from.
class InteractionContext {
  const InteractionContext({required this.session, required this.l10n});

  final DocumentSession session;
  final AppLocalizations l10n;
}

/// What one command adds to the generic interaction surfaces.
///
/// A command only supplies canvas behaviour, candidates and copy. Text, the
/// hub field and the guide are generic.
class InteractionPolicy {
  const InteractionPolicy({
    this.prompt,
    this.options,
    this.preview,
    this.candidates,
    this.validate,
    this.defaultValue,
    this.filter,
    this.minCount = 1,
    this.single = false,
    this.closeable = false,
  });

  /// Overrides the prompt derived from the declaration.
  final String? Function(InteractionHeader header, InteractionContext context)?
  prompt;

  /// Keywords offered in the guide, derived from the current state.
  final List<String> Function(InteractionModel model)? options;

  /// Shapes drawn while a point is being picked.
  final List<OverlayShape> Function(InteractionModel model, Vec2 cursor)?
  preview;

  /// Names offered by a text step.
  final InputCandidates? Function(
    InteractionHeader header,
    InteractionContext context,
  )?
  candidates;

  /// Validates a text step before the hub accepts it.
  final InputValidation<String>? Function(
    String raw,
    InteractionHeader header,
    InteractionContext context,
  )?
  validate;

  /// A value the step starts with.
  final Object? Function(InteractionHeader header, InteractionContext context)?
  defaultValue;

  /// Restricts a selection step.
  final SelectionFilter? Function(InteractionHeader header)? filter;

  final int minCount;
  final bool single;
  final bool closeable;
}

final Map<String, InteractionPolicy> _policies = {};

/// Teaches the screen how [commandId] draws its interaction.
void registerInteractionPolicy(String commandId, InteractionPolicy policy) {
  _policies[commandId] = policy;
}

InteractionPolicy? interactionPolicyFor(String commandId) =>
    _policies[commandId];

/// Commands whose interaction runs on the state machine instead of the old
/// prompt bus. The set grows as commands migrate.
const _stateCommands = <String>{'draw.circle', 'edit.erase'};

bool usesStateInteraction(String commandId) =>
    _stateCommands.contains(commandId);

/// Builds the model the runtime is waiting to render, or null when the step
/// still belongs to the old path.
InteractionModel? interactionModelFor({
  required String tabId,
  required String commandId,
  required CommandSpec spec,
  required CommandRun values,
  required InputDecl step,
  required DocumentSession session,
  required AppLocalizations l10n,
}) {
  if (!usesStateInteraction(commandId)) return null;
  final policy = interactionPolicyFor(commandId);
  final context = InteractionContext(session: session, l10n: l10n);
  var header = InteractionHeader(
    tabId: tabId,
    commandId: commandId,
    step: step,
    values: values,
    prompt: step.description.isEmpty
        ? 'Specify ${step.name}:'
        : step.description,
    options: step.kind == InputKind.keyword ? step.options : const [],
  );
  final prompt = policy?.prompt?.call(header, context);
  if (prompt != null) header = header.copyWith(prompt: prompt);
  final anchor = step.from == null ? null : values.value<Vec2>(step.from!);
  final defaultValue =
      policy?.defaultValue?.call(header, context) ?? step.defaultValue;
  return switch (step.kind) {
    InputKind.point => InteractionModel.point(
      header: header,
      anchor: anchor,
      finishable: !step.required,
    ),
    InputKind.distance => InteractionModel.distance(
      header: header,
      anchor: anchor,
    ),
    InputKind.angle => InteractionModel.angle(header: header, anchor: anchor),
    InputKind.text => InteractionModel.text(
      header: header,
      defaultValue: defaultValue as String?,
      candidates: policy?.candidates?.call(header, context),
    ),
    InputKind.number => InteractionModel.number(
      header: header,
      defaultValue: defaultValue as double?,
    ),
    InputKind.integer => InteractionModel.integer(
      header: header,
      defaultValue: defaultValue as int?,
    ),
    InputKind.keyword => InteractionModel.keyword(
      header: header,
      defaultValue: defaultValue as String?,
    ),
    InputKind.confirm => InteractionModel.confirm(
      header: header,
      defaultValue: defaultValue as bool?,
    ),
    InputKind.selection => InteractionModel.selection(
      header: header,
      minCount: policy?.minCount ?? 1,
      single: policy?.single ?? false,
    ),
    InputKind.entity => InteractionModel.selection(
      header: header,
      minCount: 1,
      single: true,
    ),
    InputKind.window => InteractionModel.window(header: header),
    InputKind.points => InteractionModel.pointRun(
      header: header,
      closeable: policy?.closeable ?? false,
      undoLabel: l10n.undo,
      closeLabel: l10n.close,
      finishLabel: l10n.finish,
    ),
    _ => null,
  };
}

/// Installs the policies for commands already on the state machine.
void registerInteractionPolicies() {
  registerInteractionPolicy(
    'draw.circle',
    InteractionPolicy(
      prompt: (header, context) => header.step.name == 'center'
          ? context.l10n.prompt_specify_center_point
          : context.l10n.prompt_specify_radius,
      preview: (model, cursor) {
        if (model is! DistanceInteractionModel) return const [];
        final center = model.anchor;
        if (center == null) return const [];
        return [
          OverlayArc(center: center, radius: center.distanceTo(cursor)),
          OverlayLine(center, cursor),
        ];
      },
    ),
  );
  registerInteractionPolicy(
    'edit.erase',
    InteractionPolicy(
      prompt: (header, context) => context.l10n.prompt_select_objects_to_erase,
    ),
  );
}
