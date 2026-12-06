import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _category = 'Diagnostics';

/// A snapshot of the live renderer: scene, caches, atlas and frame timing.
///
/// This is host diagnostics, not drawing business, so it lives on its own
/// command ids and its own MCP tool. `query.session` stays a description of
/// the drawing and the user's session.
const _spec = CommandSpec(
  id: 'perf.session',
  title: 'Performance Snapshot',
  category: _category,
  description:
      'Returns live render statistics for the session: retained scene, build '
      'time, submitted segment and draw-call counts, block cache, text atlas '
      'and the rolling build/raster frame percentiles. Use perf.reset before '
      'measuring a cold build.',
  aliases: ['perf'],
  inputs: [],
);

class PerfSessionCommand extends Command {
  const PerfSessionCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams run,
  ) async {
    final data = shell.describeRender(session);
    if (data.isEmpty) {
      return const CommandResult.ok(
        message: 'This session has no canvas to measure.',
        data: {'supported': false},
      );
    }
    final render = data['render'];
    final frame = data['frame'];
    final parts = <String>[];
    if (render is Map) {
      parts.add('${render['drawnSegments']} / ${render['segments']} segments');
      parts.add('${_ms(render['sceneBuildMs'])} ms scene build');
    }
    if (frame is Map) {
      parts.add('${_ms(frame['buildP50Ms'])} ms build p50');
      parts.add('${_ms(frame['rasterP50Ms'])} ms raster p50');
    }
    return CommandResult.ok(
      message: parts.isEmpty
          ? 'Performance snapshot reported.'
          : parts.join(', '),
      data: {...data, 'supported': true},
    );
  }
}

String _ms(Object? value) {
  if (value is num) return value.toStringAsFixed(1);
  return '$value';
}
