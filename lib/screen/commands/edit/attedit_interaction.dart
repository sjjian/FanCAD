import '../../widgets/interaction/command_interaction_widget.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../widgets/interaction/interaction_tools.dart';
import '../interactions.dart';

/// Select the reference, then answer its attribute prompts when no tag or
/// value was supplied.
class AtteditInteraction extends CommandInteractionWidget {
  const AtteditInteraction(super.session, super.tools);

  @override
  CommandInteractionState<AtteditInteraction> createState() => _AtteditInteractionState();
}

class _AtteditInteractionState extends CommandInteractionState<AtteditInteraction> {
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools prompts,
  ) async {
    switch (decl.name) {
      case 'ids':
        return stepOf(prompts.selection(
          prompt: prompts.l10n.prompt_select_block_reference,
        ));
      case 'value':
        final tag = values.value<String>('tag')?.trim();
        if (tag == null || tag.isEmpty) return const CommandStep.skip();
        final insert = _firstInsert(values, prompts);
        if (insert == null) return const CommandStep.skip();
        final def = _definitionFor(
          prompts.session.document.attdefsOf(insert.blockName),
          tag,
        );
        if (def == null) return const CommandStep.skip();
        return stepOf(prompts.text(
          prompt: _prompt(def),
          defaultValue: insert.attributeValue(def.tag, def.defaultValue),
        ));
      case 'tag':
        return const CommandStep.skip();
      case 'values':
        if (values.has('tag') ||
            values.has('value') ||
            values.extra<Map<String, String>>('attributeUpdates') != null) {
          return const CommandStep.skip();
        }
        final insert = _firstInsert(values, prompts);
        if (insert == null) return const CommandStep.skip();
        final updates = <String, String>{};
        for (final def in prompts.session.document.attdefsOf(
          insert.blockName,
        )) {
          if (def.constant) continue;
          updates[def.tag] =
              await prompts.text(
                prompt: _prompt(def),
                defaultValue: insert.attributeValue(def.tag, def.defaultValue),
              ) ??
              insert.attributeValue(def.tag, def.defaultValue);
        }
        return const CommandStep.skip();
      default:
        return const CommandStep.skip();
    }
  }

  InsertEntity? _firstInsert(CommandRun values, InteractionTools prompts) {
    final ids = values.value<List<int>>('ids') ?? const <int>[];
    for (final id in ids) {
      final entity = prompts.session.document.entity(id);
      if (entity is InsertEntity) return entity;
    }
    return null;
  }

  AttdefEntity? _definitionFor(List<AttdefEntity> defs, String tag) {
    final key = tag.toUpperCase();
    for (final def in defs) {
      if (def.tag.toUpperCase() == key) return def;
    }
    return null;
  }

  String _prompt(AttdefEntity def) =>
      'ATTEDIT  ${def.prompt.isEmpty ? def.tag : def.prompt}:';
}
