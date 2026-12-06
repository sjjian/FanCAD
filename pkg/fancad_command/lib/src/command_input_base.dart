import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

import 'command.dart';
import 'input.dart';

/// Convenience prompt methods built on [CommandInput.ask].
///
/// Implementations supply [ask]; everything else is protocol code. That keeps
/// the interactive, scripted and fallback inputs from growing three copies of
/// the same parameter rules.
///
/// The concrete presentation, default and empty-answer rules live on the spec
/// classes: `PointInputSpec.prompt(...)` knows what a point step shows, and
/// `NumberInputSpec.prompt(...)` knows how a default changes emptiness. This
/// class only chooses the spec and unwraps the answer, so adding a new input
/// type does not touch every host.
abstract class CommandInputBase implements CommandInput {
  @override
  Future<T?> ask<T>(InputSpec<T> spec);

  /// Applies [InputSpec.validator] to a resolved value.
  ///
  /// Returns null when the validator rejects it, which lets an interactive
  /// prompt ask again without ending the command.
  @protected
  T? validateOrNull<T>(InputSpec<T> spec, T? value) {
    if (value == null) return null;
    final validator = spec.validator;
    if (validator == null) return value;
    final result = validator(value is String ? value : '$value');
    return result.canAccept ? result.value : null;
  }

  /// Applies [InputSpec.validator] and throws instead of asking again.
  ///
  /// Non-interactive hosts use this so AI, MCP and scripts reject the same
  /// values a person would have to correct at the prompt.
  @protected
  T validateValue<T>(InputSpec<T> spec, T value) {
    final validator = spec.validator;
    if (validator == null) return value;
    final result = validator(value is String ? value : '$value');
    if (result.canAccept && result.value != null) return result.value as T;
    throw CommandCancelled(
      result.error ?? 'Invalid value for ${spec.effectivePresentation.action}',
    );
  }

  @override
  Future<Vec2> point(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      PointInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<Vec2?> pointOrNull(String message, {Vec2? basePoint, String? name}) =>
      ask(
        PointInputSpec.prompt(
          message,
          name: name,
          basePoint: basePoint,
          emptyPolicy: InputEmptyPolicy.finish,
        ),
      );

  @override
  Future<PointOrKeyword?> pointOrKeyword(
    String message, {
    Vec2? basePoint,
    List<String> keywords = const [],
    String? name,
  }) => ask(
    PointOrKeywordInputSpec.prompt(
      message,
      name: name,
      basePoint: basePoint,
      keywords: keywords,
    ),
  );

  @override
  Future<double> distance(
    String message, {
    Vec2? basePoint,
    String? name,
  }) async {
    final value = await ask(
      DistanceInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<double> angle(String message, {Vec2? basePoint, String? name}) async {
    final value = await ask(
      AngleInputSpec.prompt(message, name: name, basePoint: basePoint),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<double> number(
    String message, {
    double? defaultValue,
    String? name,
  }) async {
    final value = await ask(
      NumberInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<int> integer(String message, {int? defaultValue, String? name}) async {
    final value = await ask(
      IntegerInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<String> text(
    String message, {
    String? defaultValue,
    InputNameMode nameMode = InputNameMode.free,
    InputCandidates? candidates,
    InputValidator<String>? validator,
    String? name,
  }) async {
    final value = await ask(
      TextInputSpec.prompt(
        message,
        name: name,
        defaultValue: defaultValue,
        nameMode: nameMode,
        candidates: candidates,
        validator: validator,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<String> keyword(
    String message,
    List<String> options, {
    String? defaultOption,
    String? name,
  }) async {
    final value = await ask(
      KeywordInputSpec.prompt(
        message,
        options,
        name: name,
        defaultOption: defaultOption,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<bool> confirm(
    String message, {
    bool defaultValue = false,
    String? name,
  }) async {
    final value = await ask(
      ConfirmInputSpec.prompt(message, name: name, defaultValue: defaultValue),
    );
    return value ?? defaultValue;
  }

  @override
  Future<int> entity(
    String message, {
    SelectionFilter? filter,
    String? name,
  }) async {
    final value = await ask(
      EntityInputSpec.prompt(message, name: name, filter: filter),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<List<int>> selection(
    String message, {
    bool useExistingSelection = true,
    bool single = false,
    String? name,
  }) async {
    final value = await ask(
      SelectionInputSpec.prompt(
        message,
        name: name,
        useExistingSelection: useExistingSelection,
        single: single,
      ),
    );
    if (value == null) throw const CommandCancelled();
    return value;
  }

  @override
  Future<Bounds2> window(String message, {String? name}) async {
    final value = await ask(WindowInputSpec.prompt(message, name: name));
    if (value == null) throw const CommandCancelled();
    return value;
  }
}
