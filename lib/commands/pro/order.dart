import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';
import 'layout_helpers.dart';

const _category = 'Output';

const _spec = CommandSpec(
  id: 'layout.order',
  title: 'Layout Order',
  category: _category,
  description:
      'Moves a paper tab in the layout strip. Model stays first. '
      'index is the destination among paper tabs (0 = first paper). '
      'Or pass before / after another tab name.',
  aliases: ['layoutorder', 'movelayout'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'name',
      required: false,
      description: 'Tab to move. Defaults to the current paper layout.',
    ),
    InputDecl(
      kind: InputKind.integer,
      name: 'index',
      required: false,
      description: 'Destination among paper tabs, from 0',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'before',
      required: false,
      description: 'Insert before this tab',
    ),
    InputDecl(
      kind: InputKind.text,
      name: 'after',
      required: false,
      description: 'Insert after this tab',
    ),
  ],
);

class LayoutOrderCommand extends Command {
  const LayoutOrderCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    var requested = run.value<String>('name')?.trim() ?? '';
    if (requested.isEmpty) {
      if (!session.document.activeLayout.isModelSpace) {
        requested = session.document.activeLayoutName;
      } else {
        return const CommandResult.failed('No layout was chosen.');
      }
    }
    final source = layoutNamed(session.document, requested);
    if (source == null) {
      return CommandResult.failed('No layout named $requested');
    }
    if (source.isModelSpace) {
      return const CommandResult.failed('Model stays first.');
    }

    final index = run.value<int>('index');
    final before = run.value<String>('before')?.trim() ?? '';
    final after = run.value<String>('after')?.trim() ?? '';
    final destCount = [
      if (index != null) 'index',
      if (before.isNotEmpty) 'before',
      if (after.isNotEmpty) 'after',
    ];
    if (destCount.isEmpty) {
      return const CommandResult.failed(
        'Supply index, before or after to place the tab.',
      );
    }
    if (destCount.length > 1) {
      return const CommandResult.failed(
        'Supply only one of index, before or after.',
      );
    }
    if (index != null && index < 0) {
      return const CommandResult.failed('Tab index cannot be negative.');
    }

    final papers = [
      for (final layout in session.document.layouts)
        if (!layout.isModelSpace) layout,
    ];
    if (papers.length < 2) {
      return CommandResult.ok(
        message: 'Layout "${source.name}" is already in place.',
        data: {
          'name': source.name,
          'order': [for (final layout in session.document.layouts) layout.name],
        },
      );
    }

    final remaining = [
      for (final layout in papers)
        if (layout.name != source.name) layout,
    ];
    var insertAt = remaining.length;
    if (index != null) {
      insertAt = index > remaining.length ? remaining.length : index;
    } else if (before.isNotEmpty) {
      final target = layoutNamed(session.document, before);
      if (target == null) {
        return CommandResult.failed('No layout named $before');
      }
      if (target.isModelSpace) {
        return const CommandResult.failed('Cannot place a tab before Model.');
      }
      if (target.name == source.name) {
        return CommandResult.ok(
          message: 'Layout "${source.name}" is already in place.',
          data: {
            'name': source.name,
            'order': [
              for (final layout in session.document.layouts) layout.name,
            ],
          },
        );
      }
      insertAt = remaining.indexWhere((item) => item.name == target.name);
    } else {
      final target = layoutNamed(session.document, after);
      if (target == null) {
        return CommandResult.failed('No layout named $after');
      }
      if (target.isModelSpace) {
        insertAt = 0;
      } else if (target.name == source.name) {
        return CommandResult.ok(
          message: 'Layout "${source.name}" is already in place.',
          data: {
            'name': source.name,
            'order': [
              for (final layout in session.document.layouts) layout.name,
            ],
          },
        );
      } else {
        insertAt = remaining.indexWhere((item) => item.name == target.name) + 1;
      }
    }
    if (insertAt < 0) {
      return const CommandResult.failed('The destination tab is missing.');
    }

    final next = [...remaining]..insert(insertAt, source);
    final sameOrder =
        next.length == papers.length &&
        [
          for (var i = 0; i < next.length; i++) next[i].name == papers[i].name,
        ].every((item) => item);
    if (sameOrder) {
      return CommandResult.ok(
        message: 'Layout "${source.name}" is already in place.',
        data: {
          'name': source.name,
          'order': [for (final layout in session.document.layouts) layout.name],
        },
      );
    }

    final model = session.document.layouts.firstWhere(
      (layout) => layout.isModelSpace,
    );
    final committed = editCommand(session, run, 'Layout Order', (transaction) {
      if (model.tabOrder != 0) {
        transaction.putLayout(model.copyWith(tabOrder: 0));
      }
      for (var i = 0; i < next.length; i++) {
        final order = i + 1;
        if (next[i].tabOrder != order) {
          transaction.putLayout(next[i].copyWith(tabOrder: order));
        }
      }
    });
    if (committed == null) {
      return const CommandResult.failed('The tab order was not changed.');
    }
    shell.invalidate();
    return CommandResult(
      status: CommandStatus.ok,
      message: 'Moved "${source.name}" to paper tab $insertAt.',
      data: {
        'name': source.name,
        'index': insertAt,
        'order': [model.name, for (final layout in next) layout.name],
      },
      transaction: committed,
    );
  }
}
