import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import '../preview.dart';
import 'helpers.dart';

const _category = 'Modify';

const _spec = CommandSpec(
  id: 'edit.minsert',
  title: 'MInsert',
  category: _category,
  description:
      'Places a rectangular array of a named block as one insert. The '
      'copies stay one object, so moving the insert moves the whole grid.',
  aliases: ['minsert'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Block to array',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'columns',
      description: 'Number of columns',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'rows',
      description: 'Number of rows',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'columnSpacing',
      required: false,
      description: 'Distance between columns',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'rowSpacing',
      required: false,
      description: 'Distance between rows',
    ),
    InputDecl(
      kind: InputKind.json,
      name: 'attributes',
      required: false,
      description: 'Attribute tag to value map',
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      required: false,
      defaultValue: 1.0,
      description: 'Uniform scale factor',
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'rotation',
      required: false,
      defaultValue: 0.0,
      description: 'Rotation in degrees',
    ),
    InputDecl(
      kind: InputKind.point,
      name: 'at',
      description: 'Insertion point of the first cell',
    ),
  ],
);

class EditMinsertCommand extends Command {
  const EditMinsertCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final requested = (run.value<String>('name') ?? '').trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('MINSERT needs a block name.');
    }
    final block = insertableBlock(session.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    final columns = run.value<int>('columns') ?? 1;
    final rows = run.value<int>('rows') ?? 1;
    if (columns < 1 || rows < 1) {
      return const CommandResult.failed(
        'MINSERT needs at least one column and one row.',
      );
    }
    if (columns == 1 && rows == 1) {
      return const CommandResult.failed(
        'MINSERT needs more than one row or column. Use INSERT for a single copy.',
      );
    }
    final columnSpacing = columns == 1
        ? 0.0
        : run.value<double>('columnSpacing') ?? 0.0;
    final rowSpacing = rows == 1 ? 0.0 : run.value<double>('rowSpacing') ?? 0.0;
    if (columns > 1 && columnSpacing.abs() < 1e-12) {
      return const CommandResult.failed(
        'Column spacing must be non-zero when there is more than one column.',
      );
    }
    if (rows > 1 && rowSpacing.abs() < 1e-12) {
      return const CommandResult.failed(
        'Row spacing must be non-zero when there is more than one row.',
      );
    }
    final scale = run.value<double>('scale') ?? 1;
    if (scale.abs() < 1e-12) {
      return const CommandResult.failed('Insert scale cannot be zero.');
    }
    final rotation = (run.value<double>('rotation') ?? 0) * math.pi / 180;
    final at = run.value<Vec2>('at')!;
    final attributes = attributeDefaults(session.document, block.name);
    final provided = run.value<Map<String, Object?>>('attributes');
    if (provided != null) {
      for (final entry in provided.entries) {
        attributes[entry.key] = '${entry.value}';
      }
    }
    final committed = editCommand(session, run, 'MInsert', (transaction) {
      transaction.add(
        InsertEntity(
          id: 0,
          props: EntityProps(layer: session.document.currentLayer),
          blockName: block.name,
          position: at,
          scale: Vec2(scale, scale),
          rotation: rotation,
          columnCount: columns,
          rowCount: rows,
          columnSpacing: columnSpacing,
          rowSpacing: rowSpacing,
          attributes: attributes,
        ),
      );
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was inserted.');
    }
    session.selection.replace(committed.change.added);
    return CommandResult(
      status: CommandStatus.ok,
      message: 'MInsert "${block.name}": $columns×$rows references.',
      data: {'block': block.name, 'ids': committed.change.added},
      transaction: committed,
    );
  }

  @override
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) {
    if (current.name != 'at') return null;
    final requested = (partial.value<String>('name') ?? '').trim();
    final block = insertableBlock(document, requested);
    if (block == null) return null;
    final columns = partial.value<int>('columns') ?? 1;
    final rows = partial.value<int>('rows') ?? 1;
    if (columns < 1 || rows < 1 || (columns == 1 && rows == 1)) return null;
    final scale = partial.value<double>('scale') ?? 1;
    if (scale.abs() < 1e-12) return null;
    final rotation = (partial.value<double>('rotation') ?? 0) * math.pi / 180;
    final columnSpacing = columns == 1
        ? 0.0
        : partial.value<double>('columnSpacing') ?? 0.0;
    final rowSpacing = rows == 1
        ? 0.0
        : partial.value<double>('rowSpacing') ?? 0.0;
    if (columns > 1 && columnSpacing.abs() < 1e-12) return null;
    if (rows > 1 && rowSpacing.abs() < 1e-12) return null;
    final ghost = InsertEntity(
      id: 0,
      blockName: block.name,
      position: Vec2.zero(),
      scale: Vec2(scale, scale),
      rotation: rotation,
      columnCount: columns,
      rowCount: rows,
      columnSpacing: columnSpacing,
      rowSpacing: rowSpacing,
    );
    final outlines = previewOutline(document, ghost);
    if (outlines.isEmpty) return null;
    return (cursor) => [for (final shape in outlines) shape.translated(cursor)];
  }
}
