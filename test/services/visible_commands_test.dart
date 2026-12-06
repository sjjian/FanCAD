import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:flutter/widgets.dart';
import 'package:fancad/models/command_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late CommandRegistry registry;
  late VisibleCommands visible;

  CommandDescriptor command(
    String id, {
    List<String> aliases = const [],
    String? title,
  }) => CommandDescriptor(
      spec: CommandSpec(
        id: id,
        title: title ?? id,
        aliases: aliases,
        inputs: const [],
      ),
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
    visible = VisibleCommands(registry);
  });

  test('visible commands drop the redesign groups', () {
    expect(visible.all.map((CommandEntry descriptor) => descriptor.id), [
      'draw.line',
    ]);
  });

  test('search filters hidden commands after scoring', () {
    final l10n = lookupAppLocalizations(const Locale('en'));

    expect(visible.search('area', l10n), isEmpty);
    expect(
      visible
          .search('line', l10n)
          .map((CommandEntry descriptor) => descriptor.id),
      ['draw.line'],
    );
  });

  test('shown hides a command the policy drops', () {
    // Repeat-last is per drawing tab, so the caller supplies the id and this
    // only decides whether the UI may show it.
    expect(visible.shown(null), isNull);
    expect(visible.shown('query.area'), isNull);
    expect(visible.shown('nope'), isNull);
    expect(visible.shown('draw.line')?.id, 'draw.line');
  });

  test('find still inspects hidden commands', () {
    expect(visible.find('query.area')?.id, 'query.area');
    expect(visible.find('aa')?.id, 'query.area');
    expect(visible.find('s')?.id, 'edit.stretch');
  });

  test('hidden commands execute by full id only', () {
    expect(visible.findForExecution('query.area')?.id, 'query.area');
    expect(visible.findForExecution('QUERY.AREA')?.id, 'query.area');
    expect(visible.findForExecution('aa'), isNull);
    expect(visible.findForExecution('Area'), isNull);

    expect(visible.findForExecution('draw.line')?.id, 'draw.line');
    expect(visible.findForExecution('l')?.id, 'draw.line');
    expect(visible.findForExecution('Line')?.id, 'draw.line');
  });

  test('parseForExecution rejects a hidden alias as unresolved', () {
    final byId = visible.parseForExecution('query.area');
    expect(byId?.descriptor?.id, 'query.area');

    final byAlias = visible.parseForExecution('aa');
    expect(byAlias, isNotNull);
    expect(byAlias!.isResolved, isFalse);
    expect(byAlias.verb, 'aa');

    final byVisibleAlias = visible.parseForExecution('l');
    expect(byVisibleAlias?.descriptor?.id, 'draw.line');
  });
}
