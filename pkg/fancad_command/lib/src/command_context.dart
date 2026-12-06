import 'dart:math' as math;

import 'package:fancad_core/fancad_core.dart';

import 'command_input.dart';
import 'command_services.dart';

/// Everything a command handler receives.
class CommandContext {
  CommandContext({
    required this.session,
    required this.args,
    required this.input,
    CommandServices? services,
    CommandUiPort? ui,
    CommandViewPort? view,
    CommandDrawingPort? drawing,
    RenderStatsSource? renderStats,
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
  final CommandArgs args;
  final CommandInput input;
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

  /// Resolves a point parameter: an explicit argument wins, otherwise the user
  /// is prompted. This ordering is what lets the same command be scripted.
  Future<Vec2> resolvePoint(
    String name,
    String prompt, {
    Vec2? basePoint,
  }) async {
    final provided = args.point(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.point(prompt, basePoint: basePoint, name: name);
  }

  Future<double> resolveNumber(
    String name,
    String prompt, {
    double? defaultValue,
  }) async {
    final provided = args.number(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.number(prompt, defaultValue: defaultValue, name: name);
  }

  Future<String> resolveText(
    String name,
    String prompt, {
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
  }) async {
    final provided = args.text(name);
    if (provided != null && provided.isNotEmpty) {
      args.consume(name);
      return provided;
    }
    return input.text(
      prompt,
      defaultValue: defaultValue,
      nameMode: nameMode,
      candidates: candidates,
      validator: validator,
      name: name,
    );
  }

  /// Resolves an entity set: explicit ids, then (interactively) the current
  /// selection, then a pick prompt. Headless callers must pass ids — a leftover
  /// pick is not a silent target.
  Future<List<int>> resolveSelection(
    String name,
    String prompt, {
    bool single = false,
  }) async {
    final provided = args.ids(name);
    if (provided != null && provided.isNotEmpty) {
      args.consume(name);
      return provided;
    }
    // An interactive run always shows the step, with the current selection as
    // its starting value. Skipping it would hide the count and make Enter feel
    // inconsistent with every other command.
    return input.selection(
      prompt,
      useExistingSelection: input.isInteractive,
      single: single,
      name: name,
    );
  }

  /// Resolves one entity id: an explicit argument, then a single pick.
  Future<int> resolveEntity(
    String name,
    String prompt, {
    SelectionFilter? filter,
  }) async {
    final provided = args.integer(name);
    if (provided != null) {
      args.consume(name);
      return provided;
    }
    return input.entity(prompt, filter: filter, name: name);
  }
}

class CoordinateParser {
  const CoordinateParser._();

  /// Parses [raw] into a drawing point. [base] is the last point, needed for
  /// the relative forms. Returns null when the text is not a coordinate.
  static Vec2? parse(String raw, {Vec2? base}) {
    var text = raw.trim();
    if (text.isEmpty) return null;

    final relative = text.startsWith('@');
    if (relative) text = text.substring(1).trim();
    if (text.isEmpty) return null;

    // Polar: length < angle-in-degrees.
    final polarSplit = text.indexOf('<');
    if (polarSplit > 0) {
      final length = double.tryParse(text.substring(0, polarSplit).trim());
      final degrees = double.tryParse(text.substring(polarSplit + 1).trim());
      if (length == null || degrees == null) return null;
      final offset = Vec2.polar(degrees * math.pi / 180, length);
      if (relative) {
        if (base == null) return null;
        return base + offset;
      }
      return offset;
    }

    final parts = text.split(RegExp('[, ]+'));
    if (parts.length < 2) return null;
    final x = double.tryParse(parts[0].trim());
    final y = double.tryParse(parts[1].trim());
    if (x == null || y == null) return null;
    final point = Vec2(x, y);
    if (!relative) return point;
    if (base == null) return null;
    return base + point;
  }

  /// Parses a distance, accepting a plain number.
  static double? parseDistance(String raw) {
    final value = double.tryParse(raw.trim());
    if (value == null || !value.isFinite) return null;
    return value;
  }

  /// Parses an angle given in degrees, returning radians.
  static double? parseAngle(String raw) {
    var text = raw.trim();
    if (text.startsWith('<')) text = text.substring(1).trim();
    final degrees = double.tryParse(text);
    if (degrees == null || !degrees.isFinite) return null;
    return degrees * math.pi / 180;
  }
}
