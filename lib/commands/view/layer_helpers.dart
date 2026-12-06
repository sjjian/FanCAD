import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';

/// Asks for an existing layer from the candidate list.
///
/// Matching is case-insensitive and returns the layer's stored spelling, so a
/// command never needs to decide whether `WALLS` and `Walls` are the same row.
Future<String> resolveLayerName(CommandContext context, String prompt) async {
  final name = (await context.resolveText(
    'name',
    prompt,
    nameMode: InputNameMode.existing,
    candidates: layerCandidates(context),
    validator: (raw) => context.document.layer(raw) == null
        ? InputValidation.reject(context.l10n.layer_missing(raw))
        : InputValidation.accept(raw),
  )).trim();
  return context.document.layer(name)?.name ?? name;
}
