import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../../services/clipboard.dart';
import '../command.dart';
import '../command_base.dart';
import 'capture.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.copyBase',
  title: 'Copy with Base Point',
  category: _category,
  description:
      'Copies the selected objects to the clipboard with a base point you '
      'pick, so PASTECLIP can land that point on the insertion.',
  aliases: ['copybase'],
  inputs: [
    InputDecl(
      kind: InputKind.point,
      name: 'from',
      description: 'Base point stored on the clipboard',
    ),
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
  ],
);

class CopyBaseCommand extends Command implements CommandKeybindings {
  const CopyBaseCommand(this.store);

  final ClipboardStore store;

  @override
  CommandSpec get spec => _spec;

  @override
  List<String> get keybindings => const ['ctrl+shift+c'];

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) =>
      captureClipboard(
        session,
        run,
        store,
        ids: run.value<List<int>>('ids') ?? const <int>[],
        base: run.value<Vec2>('from'),
        verb: 'COPYBASE',
        cut: false,
      );

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'from') return null;
    return (cursor) => [OverlayPoint(cursor)];
  }
}
