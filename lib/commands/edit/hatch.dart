import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.hatch',
  title: 'Hatch Edit',
  category: _category,
  description:
      'Changes the pattern, scale or angle of selected hatches. Omit a '
      'field to leave it. Angle is in degrees.',
  aliases: ['hatchedit', 'he'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'pattern',
      required: false,
      description: 'Pattern name, or SOLID',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      description: 'Pattern scale',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'angle',
      required: false,
      description: 'Pattern rotation in degrees',
    ),
  ],
);

class EditHatchCommand extends Command {
  const EditHatchCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();

    final targets = <HatchEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final HatchEntity hatch) hatch,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed('Select at least one hatch.');
    }

    final pattern = run.value<String>('pattern')?.trim();
    final scale = run.value<double>('scale');
    final angleDeg = run.value<double>('angle');
    if (pattern == null && scale == null && angleDeg == null) {
      return const CommandResult.failed(
        'Supply a pattern, scale or angle to change.',
      );
    }
    if (scale != null && scale <= 0) {
      return const CommandResult.failed('Hatch scale must be positive.');
    }

    final committed = context.edit('Hatch Edit', (transaction) {
      for (final hatch in targets) {
        final name = pattern?.toUpperCase();
        final next = hatch.copyWith(
          patternName: name,
          solid: name == null ? null : name == 'SOLID',
          patternScale: scale,
          patternAngle: angleDeg == null ? null : angleDeg * math.pi / 180,
          // A file hatch carries its pattern definition lines already resolved
          // to their final angle and spacing. Those lines win over the name,
          // so an explicit edit must drop them or the new values never show.
          patternLines: const [],
        );
        if (next.patternName == hatch.patternName &&
            next.solid == hatch.solid &&
            next.patternScale == hatch.patternScale &&
            next.patternAngle == hatch.patternAngle &&
            next.patternLines.length == hatch.patternLines.length) {
          continue;
        }
        transaction.modify(next);
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the hatch already matches or is locked.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Edited ${committed.change.modified.length} hatch(es).',
      data: {'ids': committed.change.modified},
      transaction: committed,
    );
  }
}
