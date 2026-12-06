import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Inquiry';

/// Reports which SHX faces the renderer can actually stroke.
///
/// A style can name a font that is not on disk, or a file that parsed empty.
/// This is the read-only counterpart of the Fonts settings page, so an MCP
/// client can answer "why is this note still a system font" without guessing.
const _spec = CommandSpec(
  id: 'query.fonts',
  title: 'Fonts',
  category: _category,
  description:
      'Lists the loaded SHX faces and whether each text style resolves its '
      'main and big font. Use it when text falls back to a system font.',
  aliases: ['fonts'],
  inputs: [],
);

class QueryFontsCommand extends Command {
  const QueryFontsCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final table = await context.drawing.loadShxFontsFor(context.session);
    final families = table.families.toList()..sort();
    final styles = <Map<String, Object?>>[];
    for (final style in context.document.textStyles.values) {
      final main = table.lookup(style.fontFamily);
      final bigName = style.bigFontFamily.trim();
      final big = bigName.isEmpty ? null : table.lookup(bigName);
      styles.add({
        'style': style.name,
        'font': style.fontFamily,
        'bigFont': bigName,
        'fontGlyphs': main?.glyphCount,
        'bigFontGlyphs': big?.glyphCount,
        'fontName': main?.fontName ?? '',
      });
    }
    return CommandResult.ok(
      data: {'loaded': families.length, 'families': families, 'styles': styles},
    );
  }
}
