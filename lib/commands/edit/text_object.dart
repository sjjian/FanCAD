import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'helpers.dart';

const _category = 'Modify';

const _alignFit = {'a', 'align', 'aligned', 'f', 'fit'};

const _spec = CommandSpec(
  id: 'edit.textObject',
  title: 'Edit Text Object',
  category: _category,
  description:
      'Updates content, height, colour, justification, rotation, style, '
      'column width, width factor or oblique of selected text, mtext, '
      'attributes or leaders in one undo. Dimension text height is a '
      'dimstyle property and is ignored.',
  inputs: [
    InputDecl(
      kind: InputKind.selection,
      name: 'ids',
      description: 'Entities to operate on',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'text',
      description: 'New content, or dimension override',
      required: false,
    ),
    InputDecl(
      kind: InputKind.number,
      name: 'height',
      description: 'Cap height in drawing units',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'color',
      description: 'ACI index, #rrggbb, ByLayer or ByBlock',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'justify',
      description: 'Left, Center, Right, TL, TC, TR, ML, MC, MR, BL, BC, BR',
      required: false,
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'rotation',
      description:
          'Rotation in degrees, counter-clockwise, about the insertion',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'style',
      description: 'Text style name',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'width',
      description: 'MTEXT wrapping width. 0 means no wrap.',
      required: false,
    ),
    InputDecl(
      kind: InputKind.number,
      name: 'widthFactor',
      description: 'TEXT width factor. Must be positive.',
      required: false,
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'oblique',
      description: 'TEXT oblique angle in degrees',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'prompt',
      description:
          'Property to ask for: height, rotation, style, width, '
          'widthFactor, oblique or justify',
      required: false,
    ),
  ],
);

class EditTextObjectCommand extends Command {
  const EditTextObjectCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final ids = run.value<List<int>>('ids') ?? const <int>[];
    if (ids.isEmpty) return const CommandResult.cancelled();
    final targets = <CadEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final CadEntity entity)
          if (isTextEditTarget(entity)) entity,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed(
        'Select text, mtext, an attribute or a dimension.',
      );
    }

    final prompt = _fieldKey(run.value<String>('prompt') ?? '');
    final hasText = run.has('text');
    final hasHeight = run.has('height') || prompt == 'height';
    final hasColor = run.has('color');
    final hasJustify = run.has('justify') || prompt == 'justify';
    final hasRotation = run.has('rotation') || prompt == 'rotation';
    final hasStyle = run.has('style') || prompt == 'style';
    final hasWidth = run.has('width') || prompt == 'width';
    final hasWidthFactor = run.has('widthFactor') || prompt == 'widthfactor';
    final hasOblique = run.has('oblique') || prompt == 'oblique';
    if (!hasText &&
        !hasHeight &&
        !hasColor &&
        !hasJustify &&
        !hasRotation &&
        !hasStyle &&
        !hasWidth &&
        !hasWidthFactor &&
        !hasOblique) {
      return const CommandResult.failed(
        'Specify text, height, colour, justification, rotation, style, '
        'width, width factor or oblique.',
      );
    }

    final first = targets.first;
    final text = hasText ? (run.value<String>('text') ?? '') : null;
    final height = hasHeight
        ? run.value<double>('height') ?? textHeightOf(first) ?? 2.5
        : null;
    if (hasHeight && (height == null || height <= 0)) {
      return const CommandResult.failed('Text height must be positive.');
    }
    final color = hasColor
        ? cadColorFromJson(run.value<String>('color'))
        : null;
    var justify = hasJustify
        ? (run.value<String>('justify') ?? '').trim()
        : null;
    if (hasJustify && (justify == null || justify.isEmpty)) {
      justify = textJustifyKeyOf(first) ?? 'left';
    }
    final rotationDegrees = hasRotation
        ? run.value<double>('rotation') ??
              (textRotationOf(first, document: context.document) ?? 0) *
                  180 /
                  math.pi
        : null;
    if (hasRotation && rotationDegrees == null) {
      return const CommandResult.failed(
        'Rotation must be a number of degrees.',
      );
    }
    final rotationRadians = rotationDegrees == null
        ? null
        : rotationDegrees * math.pi / 180;
    var styleName = hasStyle ? (run.value<String>('style') ?? '').trim() : null;
    if (hasStyle && (styleName == null || styleName.isEmpty)) {
      styleName = textStyleNameOf(first) ?? context.document.currentTextStyle;
    }
    TextStyleDef? styleDef;
    if (hasStyle) {
      if (styleName == null || styleName.isEmpty) {
        return const CommandResult.failed('A text style needs a name.');
      }
      styleDef = context.document.namedTextStyle(styleName);
      if (styleDef == null) {
        return CommandResult.failed(
          'There is no text style named "$styleName".',
        );
      }
    }
    final width = hasWidth
        ? run.value<double>('width') ?? textColumnWidthOf(first) ?? 0
        : null;
    if (hasWidth && (width == null || width < 0)) {
      return const CommandResult.failed('Text width cannot be negative.');
    }
    final widthFactor = hasWidthFactor
        ? run.value<double>('widthFactor') ?? textWidthFactorOf(first) ?? 1
        : null;
    if (hasWidthFactor && (widthFactor == null || widthFactor <= 0)) {
      return const CommandResult.failed('Width factor must be positive.');
    }
    final obliqueDegrees = hasOblique
        ? run.value<double>('oblique') ??
              (textObliqueOf(first) ?? 0) * 180 / math.pi
        : null;
    if (hasOblique && obliqueDegrees == null) {
      return const CommandResult.failed('Oblique must be a number of degrees.');
    }
    if (hasJustify &&
        (justify == null ||
            EditOperations.parseTextJustify(
                  justify,
                  currentH: TextHAlign.left,
                  currentV: TextVAlign.baseline,
                ) ==
                null ||
            _alignFit.contains(
              justify.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), ''),
            ))) {
      return CommandResult.failed(
        '"$justify" is not a justification. Use Left, Center, Right or '
        'a corner code such as TL.',
      );
    }
    if (text != null && targets.any(textEditRequiresContent) && text.isEmpty) {
      return const CommandResult.failed('Text cannot be empty.');
    }

    final committed = context.edit('Edit Text', (transaction) {
      for (final entity in targets) {
        var next = entity;
        if (text != null) {
          next = entityWithEditedText(next, text) ?? next;
        }
        if (height != null) {
          next = entityWithHeight(next, height) ?? next;
        }
        if (justify != null && justify.isNotEmpty) {
          next = entityWithJustify(next, justify) ?? next;
        }
        if (rotationRadians != null) {
          next = entityWithRotation(next, rotationRadians) ?? next;
        }
        if (styleDef != null) {
          next =
              entityWithStyle(
                next,
                styleDef.name,
                fixedHeight: styleDef.height > 0 ? styleDef.height : null,
              ) ??
              next;
        }
        if (width != null) {
          next = entityWithColumnWidth(next, width) ?? next;
        }
        if (widthFactor != null) {
          next = entityWithWidthFactor(next, widthFactor) ?? next;
        }
        if (obliqueDegrees != null) {
          next =
              entityWithOblique(next, obliqueDegrees * math.pi / 180) ?? next;
        }
        if (color != null && next.props.color != color) {
          next = next.withProps(next.props.copyWith(color: color));
        }
        if (!identical(next, entity)) transaction.modify(next);
        if (entity is DimensionEntity) {
          final field = text != null
              ? decodeDrawnText(text)
              : textEditFieldValue(entity, document: context.document);
          final label = editedDimensionBlockLabel(
            context.document,
            entity,
            field,
            rotationRadians: rotationRadians,
          );
          if (label != null) transaction.modify(label);
        }
      }
    });
    if (committed == null) {
      return const CommandResult.failed(
        'Nothing changed; the objects already have those values, or '
        'they are on a locked layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Edited ${committed.change.modified.length} text object(s).',
      transaction: committed,
    );
  }
}

String _fieldKey(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
