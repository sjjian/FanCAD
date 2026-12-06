import 'dart:math' as math;

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'annot.textstyle',
  title: 'Text Style',
  category: _category,
  description:
      'Creates or edits a text style. New TEXT and MTEXT read the font, '
      'fixed height, width factor and oblique from the named style. Omit '
      'the name to list styles or to edit the current one.',
  aliases: ['style', '-style', 'textstyle', 'ddstyle'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Style to create or edit. Omit to list or edit current.',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'font',
      description: 'SHX or TTF font family recorded in the drawing',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'bigFont',
      description: 'Secondary font for CJK glyphs in SHX styles',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'height',
      description: 'Fixed height, or 0 when each object supplies height',
      required: false,
    ),
    InputDecl(
      kind: InputKind.number,
      name: 'widthFactor',
      description: 'Character width factor. Must be positive.',
      required: false,
    ),
    InputDecl(
      kind: InputKind.angle,
      name: 'oblique',
      description: 'Oblique angle in degrees',
      required: false,
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'current',
      description: 'Make this the current text style',
      required: false,
    ),
  ],
);

class AnnotTextstyleCommand extends Command {
  const AnnotTextstyleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final name = run.value<String>('name')?.trim() ?? '';
    final makeCurrent = run.value<bool>('current') ?? false;
    final hasEdits =
        (run.value<String>('font')?.trim().isNotEmpty ?? false) ||
        run.has('bigFont') ||
        run.value<double>('height') != null ||
        run.value<double>('widthFactor') != null ||
        run.value<double>('oblique') != null;
    if (name.isEmpty && !hasEdits && !makeCurrent) {
      return _listTextStyles(context);
    }

    final target = name.isEmpty ? context.document.currentTextStyle : name;
    if (target.isEmpty) {
      return const CommandResult.failed('A text style needs a name.');
    }
    final existing = context.document.namedTextStyle(target);
    if (!hasEdits) {
      if (existing == null) {
        return CommandResult.failed('No text style named $target.');
      }
      if (!makeCurrent || context.document.currentTextStyle == existing.name) {
        return CommandResult.ok(
          message: 'Current text style is ${existing.name}.',
          data: _textStyleData(existing, current: existing.name),
        );
      }
      final committed = context.edit('Current Text Style', (transaction) {
        transaction.setCurrentTextStyle(existing.name);
      });
      if (committed == null) {
        return const CommandResult.failed(
          'The current text style was not changed.',
        );
      }
      return CommandResult(
        status: CommandStatus.ok,
        message: 'Current text style is ${existing.name}.',
        data: _textStyleData(existing, current: existing.name),
        transaction: committed,
      );
    }

    final base = existing ?? TextStyleDef(name: target);
    final next = _textStyleFromArgs(run, context, base);
    if (next.$1 != null) return CommandResult.failed(next.$1!);
    final style = next.$2!;
    final committed = context.edit('Text Style', (transaction) {
      transaction.putTextStyle(style);
      if (makeCurrent || existing == null) {
        transaction.setCurrentTextStyle(style.name);
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The text style was not saved.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: existing == null
          ? 'Created text style ${style.name}.'
          : 'Updated text style ${style.name}.',
      data: _textStyleData(
        style,
        current: makeCurrent || existing == null
            ? style.name
            : context.document.currentTextStyle,
      ),
      transaction: committed,
    );
  }
}

CommandResult _listTextStyles(CommandContext context) {
  final current = context.document.currentTextStyle;
  final styles = [
    for (final style in context.document.textStyles.values)
      _textStyleData(style, current: current),
  ];
  return CommandResult.ok(
    message: '${styles.length} text style(s). Current is $current.',
    data: {'current': current, 'styles': styles},
  );
}

Map<String, Object?> _textStyleData(
  TextStyleDef style, {
  required String current,
}) => {
  'name': style.name,
  'font': style.fontFamily,
  'bigFont': style.bigFontFamily,
  'height': style.height,
  'widthFactor': style.widthFactor,
  'oblique': style.obliqueAngle * 180 / math.pi,
  'current': style.name == current,
};

(String?, TextStyleDef?) _textStyleFromArgs(
  CommandRun run,
  CommandContext context,
  TextStyleDef base,
) {
  final font = run.value<String>('font')?.trim();
  final bigFont = run.has('bigFont')
      ? (run.value<String>('bigFont') ?? '').trim()
      : null;
  final height = run.value<double>('height') ?? base.height;
  final widthFactor = run.value<double>('widthFactor') ?? base.widthFactor;
  final obliqueDegrees = run.value<double>('oblique');
  if (height < 0) {
    return ('Text style height cannot be negative.', null);
  }
  if (widthFactor <= 0) {
    return ('Width factor must be positive.', null);
  }
  return (
    null,
    base.copyWith(
      fontFamily: (font == null || font.isEmpty) ? base.fontFamily : font,
      bigFontFamily: bigFont ?? base.bigFontFamily,
      height: height,
      widthFactor: widthFactor,
      obliqueAngle: obliqueDegrees == null
          ? base.obliqueAngle
          : obliqueDegrees * math.pi / 180,
    ),
  );
}
