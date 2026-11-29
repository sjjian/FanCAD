import 'package:fancad_command/fancad_command.dart';

import '../command_base.dart';

const _category = 'Inquiry';

/// Reports which SHX faces the renderer can actually stroke.
///
/// A style can name a font that is not on disk, or a file that parsed empty.
/// This is the read-only counterpart of the Fonts settings page, so an MCP
/// client can answer "why is this note still a system font" without guessing.
class QueryFontsCommand extends FanCadCommand {
  const QueryFontsCommand();

  @override
  String get id => 'query.fonts';
  @override
  String get title => 'Fonts';
  @override
  String get category => _category;
  @override
  List<String> get aliases => const ['fonts'];
  @override
  CommandRisk get risk => CommandRisk.readOnly;
  @override
  String get description =>
      'Lists the loaded SHX faces and whether each text style resolves its '
      'main and big font. Use it when text falls back to a system font.';

  @override
  Future<CommandResult> run(CommandContext context) async {
    final table = await context.services.loadShxFontsFor(context.session);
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
