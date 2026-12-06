import 'package:fancad/fancad.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CommandRegistry registry;
  late CommandCatalog catalog;

  CommandDescriptor command(
    String id, {
    List<String> aliases = const [],
    String? title,
  }) => CommandDescriptor(
    id: id,
    title: title ?? id,
    aliases: aliases,
    handler: (_) async => const CommandResult.ok(),
  );

  setUp(() {
    registry = CommandRegistry();
    registry.registerAll([
      command('draw.line', aliases: const ['l'], title: 'Line'),
      command('edit.stretch', aliases: const ['s']),
      command('query.area', aliases: const ['aa'], title: 'Area'),
      command('layout.list'),
      command('print.export'),
    ]);
    catalog = CommandCatalog(registry);
  });

  test('visible commands drop the redesign groups', () {
    expect(catalog.all.map((descriptor) => descriptor.id), ['draw.line']);
  });

  test('search filters hidden commands after scoring', () {
    final l10n = lookupAppLocalizations(const Locale('en'));

    expect(catalog.search('area', l10n), isEmpty);
    expect(catalog.search('line', l10n).map((descriptor) => descriptor.id), [
      'draw.line',
    ]);
  });

  test('last used stays hidden when the completed command is hidden', () {
    registry.lastCommandId = 'query.area';
    expect(catalog.lastUsed, isNull);

    registry.lastCommandId = 'draw.line';
    expect(catalog.lastUsed?.id, 'draw.line');
  });

  test('find still inspects hidden commands', () {
    expect(catalog.find('query.area')?.id, 'query.area');
    expect(catalog.find('aa')?.id, 'query.area');
    expect(catalog.find('s')?.id, 'edit.stretch');
  });

  test('hidden commands execute by full id only', () {
    expect(catalog.findForExecution('query.area')?.id, 'query.area');
    expect(catalog.findForExecution('QUERY.AREA')?.id, 'query.area');
    expect(catalog.findForExecution('aa'), isNull);
    expect(catalog.findForExecution('Area'), isNull);

    expect(catalog.findForExecution('draw.line')?.id, 'draw.line');
    expect(catalog.findForExecution('l')?.id, 'draw.line');
    expect(catalog.findForExecution('Line')?.id, 'draw.line');
  });

  test('parseCommandLine rejects a hidden alias as unresolved', () {
    final byId = catalog.parseCommandLine('query.area');
    expect(byId?.descriptor?.id, 'query.area');

    final byAlias = catalog.parseCommandLine('aa');
    expect(byAlias, isNotNull);
    expect(byAlias!.isResolved, isFalse);
    expect(byAlias.verb, 'aa');

    final visible = catalog.parseCommandLine('l');
    expect(visible?.descriptor?.id, 'draw.line');
  });
}
