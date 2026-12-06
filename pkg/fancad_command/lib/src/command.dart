import 'dart:async';

import 'package:fancad_core/fancad_core.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'params.dart';
import 'result.dart';
import 'risk.dart';
import 'schema.dart';

part 'command.freezed.dart';

/// The kind of value one parameter carries.
enum InputKind {
  point,
  points,
  distance,
  angle,
  number,
  integer,
  text,
  keyword,
  confirm,
  selection,
  entity,
  window,
  json,
}

/// One parameter a command needs.
///
/// A declaration, not a prompt. [prompt] is an optional copy key the host may
/// resolve; [from] names an earlier parameter the value is measured from.
@freezed
abstract class InputDecl with _$InputDecl {
  const factory InputDecl({
    required InputKind kind,
    required String name,
    String? from,
    @Default(true) bool required,
    Object? defaultValue,
    String? prompt,
    @Default('') String description,
    @Default(<String>[]) List<String> options,
    @Default(false) bool interactive,
    @Default(false) bool allowsEmpty,
  }) = _InputDecl;
}

/// What a command is and which parameters it needs.
@freezed
abstract class CommandSpec with _$CommandSpec {
  const factory CommandSpec({
    required String id,
    required String title,
    @Default(<InputDecl>[]) List<InputDecl> inputs,
    @Default('') String category,
    @Default('') String description,
    @Default(<String>[]) List<String> aliases,
  }) = _CommandSpec;
}

/// A registered command: a declaration and one effect.
///
/// The effect receives the drawing it acts on and the parameters a caller
/// supplied. It never collects input, asks a question or holds a flow: that is
/// the caller's job before the call.
abstract class CommandDefinition {
  const CommandDefinition();

  /// Identity and the parameters this command needs.
  CommandSpec get spec;

  /// The effect. [params] holds the decoded values.
  Future<CommandResult> execute(DocumentSession session, CommandParams params);

  /// Feedback to draw while [current] still waits for a value.
  ///
  /// A declarative pure function: it reads the drawing and the values already
  /// collected, and returns shapes for the cursor. It never collects input,
  /// waits or mutates anything, so headless callers simply ignore it.
  PreviewBuilder? preview(
    CadDocument document,
    CommandParams partial,
    InputDecl current,
  ) => null;

  /// Result for a missing required parameter when no person can answer it.
  CommandResult missingRequired(InputDecl input) =>
      CommandResult.cancelled('${spec.title} needs ${input.name}.');

  CommandRisk get risk => CommandRisk.edit;
  CommandRisk riskFor(Map<String, Object?> args) => risk;
  AiExposure get aiExposure => AiExposure.tool;
  String? get icon => null;
  List<String> get keybindings => const [];

  String? get defaultKeybinding =>
      keybindings.isEmpty ? null : keybindings.first;
  bool get repeatable => true;
  bool get requiresDrawing => true;
  String get extensionId => '';

  String get id => spec.id;
  String get title => spec.title;
  String get category => spec.category;
  String get description => spec.description;
  List<String> get aliases => spec.aliases;
  List<InputDecl> get inputs => spec.inputs;

  String get toolName => id.replaceAll('.', '_').replaceAll('-', '_');

  bool get isBuiltIn => extensionId.isEmpty;

  Map<String, Object?> toolSchema() => inputSchemaFor(inputs);

  Map<String, Object?> toToolDefinition() => {
    'name': toolName,
    'description': description.isEmpty ? title : description,
    'parameters': toolSchema(),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    if (description.isNotEmpty) 'description': description,
    'params': inputRowsFor(inputs),
    if (aliases.isNotEmpty) 'aliases': aliases,
    'risk': risk.name,
    if (extensionId.isNotEmpty) 'extensionId': extensionId,
  };
}

/// A definition backed by a closure.
class HandlerCommand extends CommandDefinition {
  const HandlerCommand({
    required this.spec,
    required this.handler,
    this.risk = CommandRisk.edit,
    this.riskOf,
    this.aiExposure = AiExposure.tool,
    this.icon,
    this.keybindings = const [],
    this.repeatable = true,
    this.requiresDrawing = true,
    this.extensionId = '',
  });

  @override
  final CommandSpec spec;

  final FutureOr<CommandResult> Function(
    DocumentSession session,
    CommandParams params,
  )
  handler;

  @override
  final CommandRisk risk;

  final CommandRisk Function(Map<String, Object?> args)? riskOf;

  @override
  final AiExposure aiExposure;

  @override
  final String? icon;

  @override
  final List<String> keybindings;

  @override
  final bool repeatable;

  @override
  final bool requiresDrawing;

  @override
  final String extensionId;

  @override
  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;

  @override
  Future<CommandResult> execute(
    DocumentSession session,
    CommandParams params,
  ) async => handler(session, params);
}
