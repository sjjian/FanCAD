import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

class EditInsertCommand extends FanCadCommand {
  const EditInsertCommand();

  @override
  String get id => 'edit.insert';
  @override
  String get title => 'Insert';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['i', 'insert'];
  @override
  String get description =>
      'Places a reference to a named block at the picked point. Scale is '
      'uniform; rotation is in degrees. Choose Multiple to keep placing, or '
      'pass a points array to stamp the same block at several locations.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec(
      name: 'name',
      type: ParamType.text,
      description: 'Block to insert',
    ),
    ParamSpec.point('at', description: 'Insertion point'),
    ParamSpec(
      name: 'points',
      type: ParamType.points,
      description: 'Array of additional [x, y] insertion points',
      required: false,
    ),
    ParamSpec(
      name: 'scale',
      type: ParamType.distance,
      description: 'Uniform scale factor',
      required: false,
      defaultValue: 1,
    ),
    ParamSpec(
      name: 'rotation',
      type: ParamType.angle,
      description: 'Rotation in degrees',
      required: false,
      defaultValue: 0,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final requested = (await context.resolveText(
      'name',
      context.commandPrompt('INSERT', context.l10n.prompt_enter_block_name),
      nameMode: InputNameMode.existing,
      candidates: blockCandidates(context),
      validator: (raw) => insertableBlock(context.document, raw) == null
          ? InputValidation.reject(context.l10n.block_missing(raw))
          : InputValidation.accept(raw),
    )).trim();
    if (requested.isEmpty) {
      return const CommandResult.failed('INSERT needs a block name.');
    }
    final block = insertableBlock(context.document, requested);
    if (block == null) {
      return CommandResult.failed(
        'There is no insertable block named "$requested".',
      );
    }
    final scale = context.args.number('scale') ?? 1;
    if (scale.abs() < 1e-12) {
      return const CommandResult.failed('Insert scale cannot be zero.');
    }
    final rotation = (context.args.number('rotation') ?? 0) * math.pi / 180;
    var points = [
      ?context.args.point('at'),
      ...editPointList(context.args['points']),
    ];
    if (points.isEmpty && context.input.isInteractive) {
      context.input.setPreview(
        _insertPreview(context, block.name, scale: scale, rotation: rotation),
      );
      try {
        final picked = await _pickInsertionPoints(context);
        if (picked == null) return const CommandResult.cancelled();
        points = picked;
      } finally {
        context.input.setPreview(null);
      }
    }
    if (points.isEmpty) {
      return const CommandResult.cancelled();
    }
    final layer = EntityProps(layer: context.document.currentLayer);
    // Place with the definition defaults, then open the attribute editor for
    // a single reference. This is the same order the insert button uses.
    final attributes = await attributeValues(
      context,
      block.name,
      promptMissing: false,
    );
    final created = [
      for (final at in points)
        InsertEntity(
          id: 0,
          props: layer,
          blockName: block.name,
          position: at,
          scale: Vec2(scale, scale),
          rotation: rotation,
          attributes: attributes,
        ),
    ];
    final committed = context.edit('Insert', (transaction) {
      transaction.addAll(created);
    });
    if (committed == null) {
      return const CommandResult.failed('Nothing was inserted.');
    }
    context.selection.replace(committed.change.added);
    final added = committed.change.added;
    if (context.input.isInteractive &&
        added.length == 1 &&
        context.document
            .attdefsOf(block.name)
            .any((definition) => definition.asksOnInsert)) {
      context.services.requestAttributeEdit(added.single);
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Insert "${block.name}": ${committed.change.added.length} reference(s).',
      data: {'block': block.name, 'ids': committed.change.added},
      transaction: committed,
    );
  }

  /// One insertion point, or a run of them when the user asks for Multiple.
  ///
  /// A single click ends the command, the way INSERT works after its dialog.
  /// The repeat loop only starts when the first prompt takes the Multiple
  /// keyword, so a stray second click cannot place another reference.
  Future<List<Vec2>?> _pickInsertionPoints(CommandContext context) async {
    var multiple = false;
    final points = <Vec2>[];
    while (points.isEmpty) {
      final pick = await context.input.pointOrKeyword(
        context.commandPrompt(
          'INSERT',
          multiple
              ? context.l10n.prompt_specify_insertion_point
              : context.l10n.prompt_specify_insertion_point_or,
        ),
        keywords: multiple ? const [] : const ['Multiple'],
      );
      if (pick == null) return null;
      if (pick.keyword == 'Multiple') {
        multiple = true;
        continue;
      }
      if (pick.point case final point?) points.add(point);
    }
    if (!multiple) return points;
    while (true) {
      final next = await context.input.pointOrNull(
        context.commandPrompt(
          'INSERT',
          context.l10n.prompt_specify_next_insertion_esc,
        ),
      );
      if (next == null) break;
      points.add(next);
    }
    return points;
  }
}

/// A ghost of [block] at the origin under the cursor, flattened once.
///
/// The preview builder only translates these shapes on every move, the same
/// way [installTransformPreview] and the paste ghost do. [InsertEntity.emit]
/// resolves nested blocks and shows attribute defaults, so the outline looks
/// like the reference that is about to land.
PreviewBuilder _insertPreview(
  CommandContext context,
  String blockName, {
  required double scale,
  required double rotation,
}) {
  final ghost = editOutline(
    context.document,
    InsertEntity(
      id: 0,
      blockName: blockName,
      position: Vec2.zero(),
      scale: Vec2(scale, scale),
      rotation: rotation,
    ),
    shxFonts: context.services.shxFontsFor(context.session),
  );
  return (cursor) => [
    OverlayPoint(cursor),
    for (final shape in ghost) shape.translated(cursor),
  ];
}
