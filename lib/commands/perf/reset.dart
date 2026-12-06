import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';

const _category = 'Diagnostics';

/// Clears the rolling frame window so the next `perf.session` measures fresh
/// frames.
///
/// With `regen` (the default) it also drops the retained display list, which
/// makes the next snapshot a cold build instead of a replay. It touches only
/// caches and the timing window; the drawing is unchanged.
const _spec = CommandSpec(
  id: 'perf.reset',
  title: 'Reset Performance Window',
  category: _category,
  description:
      'Clears the rolling build/raster frame samples and, unless regen is '
      'false, drops the retained display list so the next perf.session '
      'measures a cold build. Does not modify the drawing.',
  inputs: [
    InputDecl(
      kind: InputKind.confirm,
      name: 'regen',
      description: 'Also rebuild the display list (default true)',
      required: false,
      defaultValue: true,
    ),
  ],
);

class PerfResetCommand extends Command {
  const PerfResetCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final stats = context.renderStats;
    if (stats == null) {
      return const CommandResult.ok(
        message: 'Performance statistics are not available in this host.',
        data: {'supported': false},
      );
    }
    final regen = run.value<bool>('regen') ?? true;
    stats.resetRenderStats(context.session, regen: regen);
    return CommandResult.ok(
      message: regen
          ? 'Frame samples cleared; display regenerated.'
          : 'Frame samples cleared.',
      data: {'supported': true, 'cleared': true, 'regen': regen},
    );
  }
}
