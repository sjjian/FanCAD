import 'dart:convert';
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

/// A resolved argument map with typed accessors.
///
/// Values arrive from three places (interactive prompts, the command line, a
/// JSON tool call), so a single lenient decoder keeps command implementations
/// free of parsing noise.
class CommandArgs {
  CommandArgs(Map<String, Object?> values)
    : _values = Map<String, Object?>.from(values);

  CommandArgs.empty() : _values = {};

  final Map<String, Object?> _values;
  final Set<String> _consumed = {};

  /// Whether a command already answered [name].
  ///
  /// The context and input share one [CommandArgs], so a value resolved through
  /// either side is not offered again to the next prompt.
  bool isConsumed(String name) => _consumed.contains(name);

  void consume(String name) => _consumed.add(name);

  Map<String, Object?> get raw => Map.unmodifiable(_values);
  bool get isEmpty => _values.isEmpty;
  bool get isNotEmpty => _values.isNotEmpty;

  bool has(String name) => _values[name] != null;

  void set(String name, Object? value) => _values[name] = value;

  Object? operator [](String name) => _values[name];

  String? text(String name) {
    final value = _values[name];
    if (value == null) return null;
    return value is String ? value : value.toString();
  }

  double? number(String name) {
    final value = _values[name];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  int? integer(String name) {
    final value = _values[name];
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  bool? boolean(String name) {
    final value = _values[name];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (const {'y', 'yes', 'true', '1', 'on'}.contains(normalized)) {
        return true;
      }
      if (const {'n', 'no', 'false', '0', 'off'}.contains(normalized)) {
        return false;
      }
    }
    return null;
  }

  /// Accepts `[x, y]`, `{'x': .., 'y': ..}` or a `"x,y"` string.
  Vec2? point(String name) {
    final value = _values[name];
    return parsePoint(value);
  }

  /// Leftover-safe vertex list: array, JSON string, wrapped map, or flat pairs.
  List<Vec2> points(String name) {
    final value = _values[name] ?? _values['vertices'];
    return parsePoints(value);
  }

  /// Accepts a list of ids, a single id, or a comma separated string.
  List<int>? ids(String name) {
    final value = _values[name];
    if (value == null) return null;
    if (value is int) return [value];
    if (value is List) {
      return [
        for (final item in value)
          if (item is num)
            item.toInt()
          else if (item is String && int.tryParse(item) != null)
            int.parse(item),
      ];
    }
    if (value is String) {
      final parts = value.split(RegExp(r'[,\s]+')).where((p) => p.isNotEmpty);
      final parsed = [for (final part in parts) ?int.tryParse(part)];
      return parsed.isEmpty ? null : parsed;
    }
    return null;
  }

  Map<String, Object?>? object(String name) {
    final value = _values[name];
    return value is Map<String, Object?> ? value : null;
  }

  static Vec2? parsePoint(Object? value) {
    if (value == null) return null;
    if (value is Vec2) return value;
    if (value is List && value.length >= 2) {
      final x = value[0];
      final y = value[1];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
      if (x is String && y is String) {
        final px = double.tryParse(x);
        final py = double.tryParse(y);
        if (px != null && py != null) return Vec2(px, py);
      }
    }
    if (value is Map) {
      final x = value['x'];
      final y = value['y'];
      if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
    }
    if (value is String) {
      final parts = value.split(',');
      if (parts.length >= 2) {
        final x = double.tryParse(parts[0].trim());
        final y = double.tryParse(parts[1].trim());
        if (x != null && y != null) return Vec2(x, y);
      }
    }
    return null;
  }

  /// Leftover vertex payloads must not collapse to an empty list silently.
  ///
  /// Models often send a JSON string, a `{points: ...}` wrapper, a map keyed
  /// by index, or a flat `[x1, y1, x2, y2]` list. Those still have to become
  /// vertices. An unreadable leftover stays empty so the command can fail
  /// with a shape the model can correct.
  static List<Vec2> parsePoints(Object? value) {
    if (value == null) return const [];
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return const [];
      try {
        return parsePoints(jsonDecode(trimmed));
      } catch (_) {
        final pairs = [
          for (final part in trimmed.split(RegExp(r'[;\s]+')))
            if (part.contains(',')) ?parsePoint(part),
        ];
        return pairs;
      }
    }
    if (value is Map) {
      final nested = value['points'] ?? value['vertices'];
      if (nested != null && !identical(nested, value)) {
        return parsePoints(nested);
      }
      final keys = value.keys.map((key) => '$key').toList()..sort();
      return [for (final key in keys) ?parsePoint(value[key])];
    }
    if (value is! List) return const [];
    final asPoints = [for (final item in value) ?parsePoint(item)];
    if (asPoints.length >= 2) return asPoints;
    if (value.length >= 4) {
      final flat = <Vec2>[];
      for (var i = 0; i + 1 < value.length; i += 2) {
        final point = parsePoint([value[i], value[i + 1]]);
        if (point != null) flat.add(point);
      }
      if (flat.length >= 2) return flat;
    }
    return asPoints;
  }

  @override
  String toString() => 'CommandArgs($_values)';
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
