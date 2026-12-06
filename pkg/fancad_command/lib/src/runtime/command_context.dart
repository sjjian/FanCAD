import '../spec/command_run.dart';
import '../spec/command_step.dart';
import '../spec/input_decl.dart';
import 'package:fancad_core/fancad_core.dart';

import 'command_services.dart';

/// Collects one interaction step.
///
/// The host supplies this when it can ask a person. A headless caller passes
/// null, and the chain then only uses the values the caller supplied.
typedef CommandStepCollector =
    Future<CommandStep?> Function(CommandRun values, InputDecl decl);

/// Everything a command handler receives.
class CommandContext {
  CommandContext({
    required this.session,
    required this.args,
    CommandServices? services,
    CommandUiPort? ui,
    CommandViewPort? view,
    CommandDrawingPort? drawing,
    RenderStatsSource? renderStats,
    this.collectStep,
    this.isInteractive = false,
    this.canHandOff = false,
    this.log,
    this.source = ChangeSource.user,
    this.commandId = '',
  }) : ui = ui ?? services ?? CommandServices.none,
       view = view ?? services ?? CommandServices.none,
       drawing = drawing ?? services ?? CommandServices.none,
       renderStats =
           renderStats ??
           (services is RenderStatsSource
               ? services as RenderStatsSource
               : null);

  final DocumentSession session;

  /// Raw arguments the caller supplied, before the run decodes them.
  final Map<String, Object?> args;

  /// Asks the screen for one missing value, or null when nothing can be asked.
  final CommandStepCollector? collectStep;

  /// Whether an interaction widget can reach a person for this run.
  final bool isInteractive;

  /// True when a missing value may open the crosshair for a caller that is not
  /// the user, such as an assistant turn.
  final bool canHandOff;

  /// Command-line output for this run.
  final void Function(String message)? log;

  final ChangeSource source;
  final String commandId;

  /// UI-facing host services for this run.
  final CommandUiPort ui;

  /// View and camera host services for this run.
  final CommandViewPort view;

  /// Drawing metadata and file host services for this run.
  final CommandDrawingPort drawing;

  /// Renderer diagnostics, when the host implements them.
  final RenderStatsSource? renderStats;

  /// Ids the transaction layer refused because their layer is locked.
  ///
  /// The registry turns this into one command result note, so a partial edit
  /// cannot report success for objects that never moved.
  final Set<int> skippedByLock = {};

  CadDocument get document => session.document;
  SelectionSet get selection => session.selection;

  /// Writes one line to the command history.
  void write(String message) => log?.call(message);

  /// Runs [body] in a transaction attributed to this command's source.
  CommittedTransaction? edit(
    String label,
    void Function(Transaction transaction) body,
  ) => session.edit(
    label,
    body,
    source: source,
    onTransaction: (transaction) => skippedByLock.addAll(transaction.skipped),
  );
}
