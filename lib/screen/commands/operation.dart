import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_render/fancad_render.dart';

import '../../l10n/l10n.dart';
import '../../models/command_session.dart';
import '../../services/clipboard.dart';
import '../../services/command/command_session.dart';

/// Builds a fresh operation for one command run.
typedef CanvasOperationFactory = CanvasOperation Function();

/// The canvas-side interaction one command owns while a person drives it.
///
/// The presenter creates one operation per run, hands it every session
/// snapshot and disposes it when the run ends. An operation owns tools and
/// local picks; it sends values to [CommandSession] but never executes the
/// command itself. Feedback comes from the command's own preview, so an
/// operation only decides how a step is collected.
abstract class CanvasOperation {
  /// Applies the snapshot the session just published.
  void sync(CanvasContext context, CommandSessionModel state);

  /// Releases the tools and listeners this operation owns.
  void dispose();
}

/// The services a canvas operation may use.
class CanvasContext {
  const CanvasContext({
    required this.tools,
    required this.document,
    required this.session,
    required this.l10n,
    required this.clipboard,
  });

  final ToolController tools;
  final DocumentSession document;
  final CommandSession session;
  final AppLocalizations l10n;
  final ClipboardStore clipboard;

  /// The drawing the operation reads for previews.
  CadDocument get drawing => document.document;
}
