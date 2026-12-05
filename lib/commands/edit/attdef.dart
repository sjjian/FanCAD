import 'dart:math' as math;

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';
import 'helpers.dart';

const _category = 'Modify';

class EditAttdefCommand extends FanCadCommand {
  const EditAttdefCommand();

  @override
  String get id => 'edit.attdef';
  @override
  String get title => 'Edit Attribute Definition';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['attdefedit'];
  @override
  String get description =>
      'Changes the tag, prompt, default value, mode or text format of '
      'attribute definitions in one undo. Instance values stay on each block '
      'reference.';
  @override
  List<ParamSpec> get params => const [
    ParamSpec.selection('ids'),
    ParamSpec(
      name: 'tag',
      type: ParamType.text,
      description: 'Attribute tag',
      required: false,
    ),
    ParamSpec(
      name: 'prompt',
      type: ParamType.text,
      description: 'Prompt shown on INSERT',
      required: false,
    ),
    ParamSpec(
      name: 'default',
      type: ParamType.text,
      description: 'Default value shown by the definition',
      required: false,
    ),
    ParamSpec(
      name: 'height',
      type: ParamType.number,
      description: 'Cap height in drawing units',
      required: false,
    ),
    ParamSpec(
      name: 'rotation',
      type: ParamType.angle,
      description: 'Rotation in degrees, counter-clockwise',
      required: false,
    ),
    ParamSpec(
      name: 'style',
      type: ParamType.text,
      description: 'Text style name',
      required: false,
    ),
    ParamSpec(
      name: 'justify',
      type: ParamType.text,
      description: 'Left, Center, Right, TL, TC, TR, ML, MC, MR, BL, BC, BR',
      required: false,
    ),
    ParamSpec(
      name: 'widthFactor',
      type: ParamType.number,
      description: 'TEXT width factor. Must be positive.',
      required: false,
    ),
    ParamSpec(
      name: 'oblique',
      type: ParamType.angle,
      description: 'TEXT oblique angle in degrees',
      required: false,
    ),
    ParamSpec(
      name: 'color',
      type: ParamType.text,
      description: 'ACI index, #rrggbb, ByLayer or ByBlock',
      required: false,
    ),
    ParamSpec(
      name: 'invisible',
      type: ParamType.boolean,
      description: 'Hide the attribute value on the drawing',
      required: false,
    ),
    ParamSpec(
      name: 'constant',
      type: ParamType.boolean,
      description: 'Do not prompt for this attribute on INSERT',
      required: false,
    ),
    ParamSpec(
      name: 'verify',
      type: ParamType.boolean,
      description: 'Ask for confirmation on INSERT',
      required: false,
    ),
    ParamSpec(
      name: 'preset',
      type: ParamType.boolean,
      description: 'Use the default without prompting on INSERT',
      required: false,
    ),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final ids = await context.resolveSelection(
      'ids',
      context.l10n.prompt_select_text_objects,
    );
    final targets = <AttdefEntity>[
      for (final id in ids)
        if (context.document.entity(id) case final AttdefEntity def) def,
    ];
    if (targets.isEmpty) {
      return const CommandResult.failed(
        'Select an attribute definition to edit.',
      );
    }

    final hasTag = context.args.has('tag');
    final tag = hasTag ? (context.args.text('tag') ?? '').trim() : null;
    if (hasTag && tag!.isEmpty) {
      return const CommandResult.failed('An attribute needs a tag.');
    }
    if (hasTag && targets.length > 1) {
      return const CommandResult.failed(
        'Select one attribute definition when changing its tag.',
      );
    }
    final blockName = context.document.editedBlockName;
    if (hasTag && blockName != null) {
      for (final def in context.document.attdefsOf(blockName)) {
        if (def.id == targets.first.id) continue;
        if (def.tag.toUpperCase() == tag!.toUpperCase()) {
          return CommandResult.failed(
            'The tag "$tag" is already used in this block.',
          );
        }
      }
    }

    final hasPrompt = context.args.has('prompt');
    final prompt = hasPrompt ? (context.args.text('prompt') ?? '') : null;
    final hasDefault = context.args.has('default');
    final defaultValue = hasDefault
        ? (context.args.text('default') ?? '')
        : null;
    final color = context.args.has('color')
        ? cadColorFromJson(context.args.text('color'))
        : null;

    final height = context.args.number('height');
    if (context.args.has('height') && (height == null || height <= 0)) {
      return const CommandResult.failed('Text height must be positive.');
    }
    final rotationDegrees = context.args.number('rotation');
    if (context.args.has('rotation') && rotationDegrees == null) {
      return const CommandResult.failed(
        'Rotation must be a number of degrees.',
      );
    }
    final widthFactor = context.args.number('widthFactor');
    if (context.args.has('widthFactor') &&
        (widthFactor == null || widthFactor <= 0)) {
      return const CommandResult.failed('Width factor must be positive.');
    }
    final obliqueDegrees = context.args.number('oblique');
    if (context.args.has('oblique') && obliqueDegrees == null) {
      return const CommandResult.failed('Oblique must be a number of degrees.');
    }

    final styleName = context.args.has('style')
        ? (context.args.text('style') ?? '').trim()
        : null;
    TextStyleDef? styleDef;
    if (styleName != null) {
      if (styleName.isEmpty) {
        return const CommandResult.failed('A text style needs a name.');
      }
      styleDef = context.document.namedTextStyle(styleName);
      if (styleDef == null) {
        return CommandResult.failed(
          'There is no text style named "$styleName".',
        );
      }
    }

    final justify = context.args.has('justify')
        ? (context.args.text('justify') ?? '').trim()
        : null;
    if (justify != null) {
      if (justify.isEmpty ||
          EditOperations.parseTextJustify(
                justify,
                currentH: TextHAlign.left,
                currentV: TextVAlign.baseline,
              ) ==
              null ||
          _alignFit.contains(
            justify.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), ''),
          )) {
        return CommandResult.failed(
          '"$justify" is not a justification. Use Left, Center, Right or '
          'a corner code such as TL.',
        );
      }
    }

    final invisible = context.args.boolean('invisible');
    final constant = context.args.boolean('constant');
    final verify = context.args.boolean('verify');
    final preset = context.args.boolean('preset');
    final hasModes =
        invisible != null ||
        constant != null ||
        verify != null ||
        preset != null;
    final hasFormatting =
        height != null ||
        rotationDegrees != null ||
        styleDef != null ||
        justify != null ||
        widthFactor != null ||
        obliqueDegrees != null ||
        color != null;
    if (!hasTag && !hasPrompt && !hasDefault && !hasModes && !hasFormatting) {
      return const CommandResult.failed(
        'Specify a tag, prompt, default value, mode or text format.',
      );
    }

    final updates = <AttdefEntity>[];
    final migrations = <InsertEntity>[];
    for (final target in targets) {
      var next = target;
      if (tag != null) next = next.copyWith(tag: tag);
      if (prompt != null) next = next.copyWith(prompt: prompt);
      if (defaultValue != null) {
        next = next.copyWith(defaultValue: defaultValue);
      }
      if (invisible != null) next = next.copyWith(invisible: invisible);
      if (constant != null) next = next.copyWith(constant: constant);
      if (verify != null) next = next.copyWith(verify: verify);
      if (preset != null) next = next.copyWith(preset: preset);
      if (height != null) next = next.copyWith(height: height);
      if (rotationDegrees != null) {
        next = next.copyWith(rotation: rotationDegrees * math.pi / 180);
      }
      if (styleDef != null) {
        next = next.copyWith(
          styleName: styleDef.name,
          height: styleDef.height > 0 ? styleDef.height : next.height,
        );
      }
      if (justify != null) {
        final adjusted = entityWithJustify(next, justify);
        if (adjusted is AttdefEntity) next = adjusted;
      }
      if (widthFactor != null) {
        next = next.copyWith(widthFactor: widthFactor);
      }
      if (obliqueDegrees != null) {
        next = next.copyWith(obliqueAngle: obliqueDegrees * math.pi / 180);
      }
      if (color != null) {
        next = next.withProps(next.props.copyWith(color: color));
      }
      if (!_same(target, next)) updates.add(next);

      if (tag != null && tag != target.tag && blockName != null) {
        final conflict = _migrateTag(
          context.document,
          blockName,
          target.tag,
          tag,
          migrations,
        );
        if (conflict != null) return CommandResult.failed(conflict);
      }
    }

    if (updates.isEmpty && migrations.isEmpty) {
      return const CommandResult.failed('Nothing changed.');
    }
    final written = context.edit('Edit Attribute Definition', (transaction) {
      for (final def in updates) {
        transaction.modify(def);
      }
      for (final insert in migrations) {
        transaction.modify(insert);
      }
    });
    if (written == null) {
      return const CommandResult.failed(
        'The attribute definition was not changed; it may be on a locked '
        'layer.',
      );
    }
    return CommandResult(
      status: CommandStatus.ok,
      message:
          'Edited ${written.change.modified.length} attribute definition(s).',
      transaction: written,
    );
  }
}

const _alignFit = {'a', 'align', 'aligned', 'f', 'fit'};

String? _migrateTag(
  CadDocument document,
  String blockName,
  String oldTag,
  String newTag,
  List<InsertEntity> migrations,
) {
  final blockKey = blockName.toUpperCase();
  for (final entity in document.entities) {
    if (entity is! InsertEntity) continue;
    if (entity.blockName.toUpperCase() != blockKey) continue;
    final oldKey = _keyFor(entity.attributes, oldTag);
    if (oldKey == null) continue;
    final next = Map<String, String>.from(entity.attributes);
    final value = next.remove(oldKey)!;
    final existingKey = _keyFor(next, newTag);
    if (existingKey != null) {
      if (next[existingKey] != value) {
        return 'A block reference already has a different value for "$newTag".';
      }
    } else {
      next[newTag] = value;
    }
    migrations.add(entity.withAttributes(next));
  }
  return null;
}

String? _keyFor(Map<String, String> values, String tag) {
  final key = tag.toUpperCase();
  for (final entry in values.keys) {
    if (entry.toUpperCase() == key) return entry;
  }
  return null;
}

bool _same(AttdefEntity a, AttdefEntity b) =>
    a.tag == b.tag &&
    a.prompt == b.prompt &&
    a.defaultValue == b.defaultValue &&
    a.height == b.height &&
    a.rotation == b.rotation &&
    a.styleName == b.styleName &&
    a.widthFactor == b.widthFactor &&
    a.obliqueAngle == b.obliqueAngle &&
    a.hAlign == b.hAlign &&
    a.vAlign == b.vAlign &&
    a.invisible == b.invisible &&
    a.constant == b.constant &&
    a.verify == b.verify &&
    a.preset == b.preset &&
    a.props.color == b.props.color;
