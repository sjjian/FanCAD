import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'view.units',
  title: 'Units',
  category: _view,
  description:
      'Sets the drawing insertion units written to \$INSUNITS. '
      'Coordinates stay in these units; the value is what importers and '
      'queries use to convert.',
  aliases: ['units', 'insunits'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'units',
      required: false,
      description: 'Unit name or DXF code: mm, cm, m, in, ft, 4, …',
    ),
  ],
);

class ViewUnitsCommand extends Command {
  const ViewUnitsCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final current = session.document.insUnits;
    final raw = run.value<String>('units')?.trim() ?? current.label;
    final parsed = InsUnits.parse(raw);
    if (parsed == null) {
      return CommandResult.failed(
        '"$raw" is not a drawing unit. Use mm, cm, m, in, ft, or a '
        'DXF code 0–7.',
      );
    }
    if (parsed == current) {
      return CommandResult.ok(
        message: 'Insertion units are already ${parsed.label}.',
      );
    }
    final committed = editCommand(session, run, 'Units', (transaction) {
      transaction.setHeaderVariable(r'$INSUNITS', '${parsed.code}');
    });
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Insertion units set to ${parsed.label}.',
      transaction: committed,
    );
  }
}
