import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'xref.attach',
  title: 'Attach Xref',
  category: _category,
  description:
      'Loads another drawing as an external reference and places it in '
      'model space. Reload by attaching the same path again; existing '
      'inserts keep their position.',
  inputs: [
    InputDecl(kind: InputKind.text, name: 'path'),
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Block name. Defaults to the file stem.',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      required: false,
      description: 'Insertion point. Defaults to the origin.',
    ),
  ],
);

class XrefAttachCommand extends Command {
  const XrefAttachCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final path = run.value<String>('path') ?? '';
    final imported = await shell.drawingFiles.open(path);
    final at = run.value<Vec2>('at') ?? const Vec2.zero();
    late String name;
    final committed = editCommand(session, run, 'Attach xref', (transaction) {
      name = const XrefResolver().attach(
        host: session.document,
        foreign: imported.document,
        path: path,
        blockName: run.value<String>('name'),
        at: at,
        transaction: transaction,
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The xref was not attached.');
    }
    shell.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Attached $name from $path '
          '(${imported.entityCount} entities).',
      data: {
        'block': name,
        'entities': imported.entityCount,
        'at': [at.x, at.y],
      },
      transaction: committed,
    );
  }
}
