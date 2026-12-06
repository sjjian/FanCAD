import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import '../command.dart';
import '../command_base.dart';

const _view = 'View';

const _spec = CommandSpec(
  id: 'workbench.preferences',
  title: 'Settings...',
  category: _view,
  description: 'Opens the application settings dialog.',
  aliases: ['settings', 'options', 'prefs'],
  inputs: [
    InputDecl(
      kind: InputKind.text,
      name: 'tab',
      description:
          'Settings page: general, assistant, models, fonts, mcp or about',
      required: false,
    ),
  ],
);

class WorkbenchPreferencesCommand extends Command
    implements CommandKeybindings {
  const WorkbenchPreferencesCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  bool get requiresDrawing => false;
  @override
  String? get icon => 'settings';
  @override
  List<String> get keybindings => const ['ctrl+,'];
  @override
  CommandRisk get risk => CommandRisk.readOnly;
  @override
  bool get repeatable => false;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final tab = run.value<String>('tab') ?? '';
    context.ui.revealPanel(switch (tab) {
      'assistant' => 'preferences:assistant',
      'models' => 'preferences:models',
      'fonts' => 'preferences:fonts',
      'mcp' => 'preferences:mcp',
      'about' => 'preferences:about',
      _ => 'preferences',
    });
    return const CommandResult.ok();
  }
}
