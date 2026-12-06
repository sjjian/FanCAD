import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command_base.dart';

const _view = 'View';

class ViewZoomWindowCommand extends FanCadCommand {
  const ViewZoomWindowCommand();

  @override
  String get id => 'view.zoomWindow';
  @override
  String get title => 'Zoom Window';
  @override
  String get category => _view;
  @override
  List<String> get aliases => const ['zw', 'zoomwindow'];
  @override
  String get description => 'Zooms to a rectangle you specify.';
  @override
  List<CommandParam> get params => const [
    PointInputSpec(name: 'corner1', description: 'First corner'),
    PointInputSpec(name: 'corner2', description: 'Opposite corner'),
  ];

  @override
  Future<CommandResult> run(CommandContext context) async {
    final first = await context.resolvePoint(
      'corner1',
      context.commandPrompt(context.l10n.prompt_specify_first_corner),
    );
    context.input.setPreview((cursor) => [OverlayRect(first, cursor)]);
    final second = await context.resolvePoint(
      'corner2',
      context.commandPrompt(context.l10n.prompt_specify_opposite_corner),
      basePoint: first,
    );
    context.input.setPreview(null);
    context.services.zoomTo(Bounds2.fromCorners(first, second));
    return const CommandResult.ok();
  }
}
