import 'package:fancad_command_v2/fancad_command_v2.dart' as v2;

/// The narrow surface a command's interaction widget drives.
///
/// It carries only declarations and values: no chain, no registry, no command.
/// The widget submits a [v2.CommandStep] and the runtime applies it.
abstract interface class CommandSession {
  /// Drawing tab this interaction belongs to.
  String get tabId;

  /// Command currently collecting.
  String get commandId;

  /// Declaration for the whole run.
  v2.CommandSpec get spec;

  /// Values collected so far.
  v2.CommandRun get values;

  /// The input this step asks for.
  v2.InputDecl get step;

  /// completes with the widget's answer, or null when the run is torn down.
  Future<v2.CommandStep?> get result;

  /// Hands one step back to the runtime.
  void submit(v2.CommandStep step);

  /// Ends the interaction as cancelled.
  void cancel();
}

/// Shows one [session] and returns once the widget has submitted or the run
/// has moved on. Implemented by the workbench; the command runtime knows
/// nothing about widgets.
typedef CommandInteractionPresenter = void Function(CommandSession session);
