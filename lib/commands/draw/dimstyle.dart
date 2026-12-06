import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Draw';

const _spec = CommandSpec(
  id: 'annot.dimstyle',
  title: 'Dimension Style',
  category: _category,
  description:
      'Creates or edits a dimension style. Regenerated dimensions read '
      'text height, arrow size, extension offsets, scale and decimal '
      'places from the named style. Omit the name to list styles or to '
      'edit the current one.',
  aliases: ['dimstyle', '-dimstyle', 'ddim'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      description: 'Style to create or edit. Omit to list or edit current.',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'textHeight',
      description: 'DIMTXT, text height in drawing units',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'arrowSize',
      description: 'DIMASZ, arrowhead size',
      required: false,
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'decimalPlaces',
      description: 'DIMDEC, 0–8',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'scale',
      description: 'DIMSCALE, overall scale',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'extensionOffset',
      description: 'DIMEXO, gap from the origin to the extension line',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'extensionExtend',
      description: 'DIMEXE, extension past the dimension line',
      required: false,
    ),
    InputDecl(
      kind: InputKind.distance,
      name: 'textGap',
      description: 'DIMGAP, stored for later text placement',
      required: false,
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'textStyle',
      description: 'DIMTXSTY, text style name',
      required: false,
    ),
    InputDecl(
      kind: InputKind.confirm,
      name: 'current',
      description: 'Make this the current dimension style',
      required: false,
    ),
  ],
);

class AnnotDimstyleCommand extends Command {
  const AnnotDimstyleCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final name = run.value<String>('name')?.trim() ?? '';
    final makeCurrent = run.value<bool>('current') ?? false;
    final hasEdits =
        run.value<double>('textHeight') != null ||
        run.value<double>('arrowSize') != null ||
        run.value<int>('decimalPlaces') != null ||
        run.value<double>('scale') != null ||
        run.value<double>('extensionOffset') != null ||
        run.value<double>('extensionExtend') != null ||
        run.value<double>('textGap') != null ||
        (run.value<String>('textStyle')?.trim().isNotEmpty ?? false);
    if (name.isEmpty && !hasEdits && !makeCurrent) {
      return _listDimStyles(context);
    }

    final target = name.isEmpty ? context.document.currentDimStyle : name;
    if (target.isEmpty) {
      return const CommandResult.failed('A dimension style needs a name.');
    }
    final existing = context.document.namedDimStyle(target);
    if (!hasEdits) {
      if (existing == null) {
        return CommandResult.failed('No dimension style named $target.');
      }
      if (!makeCurrent || context.document.currentDimStyle == existing.name) {
        return CommandResult.ok(
          message: 'Current dimension style is ${existing.name}.',
          data: _dimStyleData(existing, current: existing.name),
        );
      }
      final committed = context.edit('Current DimStyle', (transaction) {
        transaction.setCurrentDimStyle(existing.name);
      });
      if (committed == null) {
        return const CommandResult.failed(
          'The current dimension style was not changed.',
        );
      }
      return CommandResult(
        status: CommandStatus.ok,
        message: 'Current dimension style is ${existing.name}.',
        data: _dimStyleData(existing, current: existing.name),
        transaction: committed,
      );
    }

    final base = existing ?? DimStyleDef(name: target);
    final next = _dimStyleFromArgs(run, context, base);
    if (next.$1 != null) return CommandResult.failed(next.$1!);
    final style = next.$2!;
    final committed = context.edit('DimStyle', (transaction) {
      transaction.putDimStyle(style);
      if (makeCurrent || existing == null) {
        transaction.setCurrentDimStyle(style.name);
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The dimension style was not saved.');
    }
    return CommandResult(
      status: CommandStatus.ok,
      message: existing == null
          ? 'Created dimension style ${style.name}.'
          : 'Updated dimension style ${style.name}.',
      data: _dimStyleData(
        style,
        current: makeCurrent || existing == null
            ? style.name
            : context.document.currentDimStyle,
      ),
      transaction: committed,
    );
  }
}

CommandResult _listDimStyles(CommandContext context) {
  final current = context.document.currentDimStyle;
  final styles = [
    for (final style in context.document.dimStyles.values)
      _dimStyleData(style, current: current),
  ];
  return CommandResult.ok(
    message: '${styles.length} dimension style(s). Current is $current.',
    data: {'current': current, 'styles': styles},
  );
}

Map<String, Object?> _dimStyleData(
  DimStyleDef style, {
  required String current,
}) => {
  'name': style.name,
  'textHeight': style.textHeight,
  'arrowSize': style.arrowSize,
  'decimalPlaces': style.decimalPlaces,
  'scale': style.scale,
  'extensionOffset': style.extensionLineOffset,
  'extensionExtend': style.extensionLineExtend,
  'textGap': style.textGap,
  'textStyle': style.textStyle,
  'current': style.name == current,
};

(String?, DimStyleDef?) _dimStyleFromArgs(
  CommandRun run,
  CommandContext context,
  DimStyleDef base,
) {
  final textHeight = run.value<double>('textHeight') ?? base.textHeight;
  final arrowSize = run.value<double>('arrowSize') ?? base.arrowSize;
  final decimals = run.value<int>('decimalPlaces') ?? base.decimalPlaces;
  final scale = run.value<double>('scale') ?? base.scale;
  final exo = run.value<double>('extensionOffset') ?? base.extensionLineOffset;
  final exe = run.value<double>('extensionExtend') ?? base.extensionLineExtend;
  final gap = run.value<double>('textGap') ?? base.textGap;
  final textStyle = run.value<String>('textStyle')?.trim();
  if (textHeight <= 0) {
    return ('Text height must be positive.', null);
  }
  if (arrowSize <= 0) {
    return ('Arrow size must be positive.', null);
  }
  if (scale <= 0) {
    return ('Dimension scale must be positive.', null);
  }
  if (decimals < 0 || decimals > 8) {
    return ('Decimal places must be between 0 and 8.', null);
  }
  if (exo < 0 || exe < 0 || gap < 0) {
    return ('Extension offset, extend and text gap cannot be negative.', null);
  }
  return (
    null,
    base.copyWith(
      textHeight: textHeight,
      arrowSize: arrowSize,
      decimalPlaces: decimals,
      scale: scale,
      extensionLineOffset: exo,
      extensionLineExtend: exe,
      textGap: gap,
      textStyle: (textStyle == null || textStyle.isEmpty)
          ? base.textStyle
          : textStyle,
    ),
  );
}
