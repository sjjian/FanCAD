import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'draw.centerLine',
  title: 'Centerline',
  category: _category,
  description:
      'Draws a centreline between two parallel lines, or through the '
      'centres of two circles or arcs. The line spans both objects and '
      'extends a little past each end.',
  aliases: ['centerline', 'cline'],
  inputs: [
    InputDecl(
      kind: InputKind.entity,
      name: 'first',
      interactive: true,
      required: false,
      description: 'First line, circle or arc',
    ),
    InputDecl(
      kind: InputKind.entity,
      name: 'second',
      interactive: true,
      required: false,
      description: 'Second line, circle or arc',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'extension',
      required: false,
      defaultValue: 2.5,
      description: 'How far the centreline overshoots each end',
    ),
  ],
);

class DrawCenterLineCommand extends Command {
  const DrawCenterLineCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  String? get icon => 'dimension';

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final firstId = run.value<int>('first');
    final secondId = run.value<int>('second');
    if (firstId == null || secondId == null || firstId == secondId) {
      return const CommandResult.cancelled();
    }
    final first = session.document.entity(firstId);
    final second = session.document.entity(secondId);
    if (first == null || second == null) {
      return const CommandResult.cancelled();
    }
    final line = DimensionOperations.centerLine(
      first,
      second,
      props: EntityProps(layer: session.document.currentLayer),
      extension: run.value<double>('extension') ?? 2.5,
    );
    if (line == null) {
      return const CommandResult.failed(
        'Centerline needs two parallel lines, or two circles or arcs '
        'with different centres.',
      );
    }
    return commitDraw(session, run, 'Centerline', [line]);
  }
}
