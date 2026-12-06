import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.changeLinetype',
  title: 'Change Linetype',
  category: _category,
  description:
      'Sets the linetype of the selected objects. Stock names '
      '(DASHED, HIDDEN, CENTER, PHANTOM, DOT, DASHDOT, DIVIDE, Continuous) '
      'are added to the drawing if they are not there yet. ByLayer and '
      'ByBlock inherit instead.',
  aliases: ['lt', 'linetype', 'chlt'],
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'linetype',
      description: 'Linetype name, ByLayer or ByBlock',
    ),
  ],
);

class EditChangeLinetypeCommand extends Command {
  const EditChangeLinetypeCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final raw = (run.value<String>('linetype') ?? '').trim();
    if (raw.isEmpty) {
      return const CommandResult.failed('A linetype name is required.');
    }

    final lower = raw.toLowerCase();
    final String applied;
    LineTypeDef? install;
    if (lower == 'bylayer') {
      applied = 'ByLayer';
    } else if (lower == 'byblock') {
      applied = 'ByBlock';
    } else {
      final existing = _lineTypeNamed(context.document, raw);
      final stock = existing ?? LineTypeDef.builtin(raw);
      if (stock == null) {
        return CommandResult.failed(
          'Unknown linetype "$raw". Use DASHED, HIDDEN, CENTER, PHANTOM, '
          'DOT, DASHDOT, DIVIDE, Continuous, ByLayer or ByBlock.',
        );
      }
      applied = stock.name;
      if (existing == null) install = stock;
    }

    final committed = context.edit('Change Linetype', (transaction) {
      if (install != null) transaction.putLineType(install);
      transaction.setLineTypeOf(ids, applied);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing changed.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Set linetype "$applied" on '
          '${committed.change.modified.length} object(s).',
      transaction: committed,
    );
  }
}

LineTypeDef? _lineTypeNamed(CadDocument document, String name) {
  final exact = document.lineTypes[name];
  if (exact != null) return exact;
  final lower = name.toLowerCase();
  for (final def in document.lineTypes.values) {
    if (def.name.toLowerCase() == lower) return def;
  }
  return null;
}
