import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../models/command_input.dart';
import '../../models/command_session.dart';
import '../../services/command/command_runs.dart';
import '../../services/command/command_session.dart';
import '../../services/workspace.dart';
import 'declared_inputs.dart';
import 'mode.dart';
import 'operation.dart';
import 'point_run.dart';

/// Drives the canvas tool for the active tab's command input.
///
/// The presenter picks one [CanvasOperation] per command run. The operation
/// owns the tool and local picks; this widget only watches session snapshots,
/// builds the context and disposes the operation when the run ends.
class CommandCanvasPresenter extends ConsumerStatefulWidget {
  const CommandCanvasPresenter({
    super.key,
    required this.tabId,
    required this.tools,
    required this.session,
  });

  final String tabId;
  final ToolController tools;
  final DocumentSession session;

  @override
  ConsumerState<CommandCanvasPresenter> createState() =>
      _CommandCanvasPresenterState();
}

class _CommandCanvasPresenterState
    extends ConsumerState<CommandCanvasPresenter> {
  CanvasOperation? _operation;
  CommandSession? _operationSession;
  DocumentTab? _operationTab;
  String? _commandId;
  String? _mode;

  CommandSession? get _session =>
      ref.read(commandRunsProvider).sessionIfAny(widget.tabId);

  DocumentTab? get _tab => ref
      .read(workspaceNotifierProvider.notifier)
      .tabs
      .where((tab) => tab.session.id == widget.tabId)
      .firstOrNull;

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    final operation = _operation;
    final tab = _operationTab;
    if (tab != null && identical(tab.commandTextSink, operation)) {
      tab.commandTextSink = null;
    }
    operation?.dispose();
    _operation = null;
    _operationSession = null;
    _operationTab = null;
    _commandId = null;
    _mode = null;
  }

  void _sync(CommandSessionModel state) {
    final session = _session;
    final commandId = state.commandId;
    if (session == null || commandId == null || state.current == null) {
      _stop();
      return;
    }
    final tab = _tab;
    if (tab == null) {
      _stop();
      return;
    }

    final canvas = CanvasContext(
      tools: widget.tools,
      document: widget.session,
      session: session,
      l10n: context.l10n,
      clipboard: ref.read(workspaceNotifierProvider.notifier).clipboard,
    );

    final mode = usesPointRun(state) ? 'points:${state.current!.name}' : 'step';
    if (!identical(_operationSession, session) ||
        _commandId != commandId ||
        _mode != mode) {
      _stop();
      _operationSession = session;
      _operationTab = tab;
      _commandId = commandId;
      _mode = mode;
      final operation = usesPointRun(state)
          ? PointRunOperation()
          : DeclaredInputsOperation();
      _operation = operation;
      if (operation is CommandTextSink) {
        tab.commandTextSink = operation as CommandTextSink;
      }
    }
    _operation!.sync(canvas, state);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(commandViewProvider(widget.tabId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(state);
    });
    return const SizedBox.shrink();
  }
}
