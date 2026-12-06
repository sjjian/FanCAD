import 'package:fancad/services/command/command_session.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

/// A [CommandSession] that records what a widget submits.
///
/// Widget tests need no runtime, chain or registry to check what an interaction
/// hands back, so this fake keeps the assertions on the widget's own output.
class FakeCommandSession implements CommandSession {
  FakeCommandSession({
    required this.spec,
    required this.step,
    CommandRun? values,
    this.tabId = 'test',
  }) : values = values ?? CommandRun(spec);

  @override
  final String tabId;

  @override
  final CommandSpec spec;

  @override
  final InputDecl step;

  @override
  final CommandRun values;

  @override
  String get commandId => spec.id;

  /// Every step the widget handed back, in order.
  final List<CommandStep> submitted = [];

  @override
  Future<CommandStep?> get result =>
      Future.value(submitted.isEmpty ? null : submitted.last);

  @override
  void submit(CommandStep step) => submitted.add(step);

  @override
  void cancel() => submit(const CommandStep.cancel());
}
