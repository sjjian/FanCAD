import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';

const _category = 'Output';

class XrefAttachCommand extends FanCadCommand {
  const XrefAttachCommand();

  @override
  String get id => 'xref.attach';
  @override
  String get title => 'Attach Xref';
  @override
  String get category => _category;
  @override
  String get description =>
      'Loads another drawing as an external reference and places it in '
      'model space. Reload by attaching the same path again; existing '
      'inserts keep their position.';
  @override
  List<CommandParam> get params => const [
    TextInputSpec(name: 'path'),
    TextInputSpec(
      name: 'name',
      required: false,
      description: 'Block name. Defaults to the file stem.',
    ),
    PointInputSpec(
      name: 'at',
      required: false,
      description: 'Insertion point. Defaults to the origin.',
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final path = await context.resolveText(
      'path',
      context.l10n.prompt_drawing_to_attach,
    );
    final imported = await context.services.drawingFiles.open(path);
    final at = context.args.point('at') ?? const Vec2.zero();
    late String name;
    final committed = context.edit('Attach xref', (transaction) {
      name = const XrefResolver().attach(
        host: context.document,
        foreign: imported.document,
        path: path,
        blockName: context.args.text('name'),
        at: at,
        transaction: transaction,
      );
    });
    if (committed == null) {
      return const CommandResult.failed('The xref was not attached.');
    }
    context.services.invalidate();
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
