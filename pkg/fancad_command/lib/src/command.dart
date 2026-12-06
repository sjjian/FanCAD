// ignore_for_file: invalid_annotation_target

import 'dart:async';

import 'package:fancad_core/fancad_core.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

import 'command_context.dart';
import 'command_input.dart';

part 'command.g.dart';

/// How risky a command is, which decides whether an AI turn may run it
/// unattended.
enum CommandRisk {
  /// Reads only. Safe to run without asking.
  readOnly,

  /// Creates or edits geometry. Undoable, so it runs then reports.
  edit,

  /// Deletes data, writes files, or touches settings. Requires confirmation
  /// when the caller is not the user.
  destructive,
}

/// Whether a command is offered to the language model as a tool.
enum AiExposure {
  /// Advertised as a callable tool.
  tool,

  /// Callable, but only after explicit user approval.
  approvalRequired,

  /// Hidden from the model, for example UI-only commands like `zoom.in`.
  ///
  /// Still listed for MCP, so a caller can run `file.open`.
  hidden,

  /// Available in the app, and left out of AI chat and MCP.
  ///
  /// Only `extensions.run`, which evaluates unsaved source, is here. Chat runs
  /// unsaved code through its own `exec` tool. Writing, deleting and running
  /// a saved extension are [approvalRequired] instead.
  hostOnly,
}

/// The outcome of running a command.
@immutable
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
class CommandResult {
  const CommandResult({
    required this.status,
    this.message = '',
    this.data,
    this.transaction,
  });

  const CommandResult.ok({this.message = '', this.data})
    : status = CommandStatus.ok,
      transaction = null;

  const CommandResult.cancelled([this.message = 'Cancelled'])
    : status = CommandStatus.cancelled,
      data = null,
      transaction = null;

  const CommandResult.failed(this.message)
    : status = CommandStatus.failed,
      data = null,
      transaction = null;

  @JsonKey(toJson: _statusName)
  final CommandStatus status;
  @JsonKey(toJson: _omitEmptyString)
  final String message;

  /// Structured payload. Returned verbatim to plugins and, for AI tool calls,
  /// serialized as the tool result.
  ///
  /// A map rather than a free-form object, because this value has to survive
  /// JSON serialisation on its way to a plugin or a model, and a named field is
  /// the difference between a result the caller can read and one it has to
  /// guess at.
  @JsonKey()
  final Map<String, Object?>? data;

  /// The transaction this command produced, when it changed the drawing.
  @JsonKey(name: 'change', includeIfNull: false, toJson: _transactionChange)
  final CommittedTransaction? transaction;

  bool get isOk => status == CommandStatus.ok;
  bool get isCancelled => status == CommandStatus.cancelled;
  bool get isFailed => status == CommandStatus.failed;

  CommandResult withTransaction(CommittedTransaction? value) => CommandResult(
    status: status,
    message: message,
    data: data,
    transaction: value,
  );

  Map<String, Object?> toJson() => _$CommandResultToJson(this);

  @override
  String toString() => 'CommandResult(${status.name}: $message)';
}

enum CommandStatus { ok, cancelled, failed }

/// The handler signature.
typedef CommandHandler =
    FutureOr<CommandResult> Function(CommandContext context);

String _statusName(CommandStatus status) => status.name;

String? _omitEmptyString(String value) => value.isEmpty ? null : value;

Map<String, Object?>? _transactionChange(CommittedTransaction? transaction) {
  if (transaction == null) return null;
  return {
    'label': transaction.label,
    'summary': transaction.summarize(),
    'added': transaction.change.added,
    'removed': transaction.change.removed,
    'modified': transaction.change.modified,
  };
}

/// A registered command.
///
/// This single declaration is simultaneously a command palette entry, a
/// command-line verb, a keybinding target, a plugin API surface and an AI tool.
@immutable
@JsonSerializable(
  createFactory: false,
  includeIfNull: false,
  ignoreUnannotated: true,
)
class CommandDescriptor {
  const CommandDescriptor({
    required this.id,
    required this.title,
    required this.handler,
    this.category = 'General',
    this.description = '',
    this.params = const [],
    this.aliases = const [],
    this.risk = CommandRisk.edit,
    this.riskOf,
    this.aiExposure = AiExposure.tool,
    this.icon,
    this.keybindings = const [],
    this.when,
    this.extensionId = '',
    this.repeatable = true,
    this.requiresDrawing = true,
  });

  /// Dotted, namespaced identifier, for example `draw.line`.
  @JsonKey()
  final String id;

  /// Human-readable name for the palette.
  @JsonKey()
  final String title;

  @JsonKey(includeToJson: false)
  final CommandHandler handler;
  @JsonKey()
  final String category;

  /// Longer explanation. Doubles as the tool description sent to the model, so
  /// it should read as instructions rather than as UI copy.
  @JsonKey(toJson: _omitEmptyString)
  final String description;

  @JsonKey(toJson: _paramsToJson)
  final List<CommandParam> params;

  /// Command-line abbreviations, mirroring AutoCAD's aliases such as `L` for
  /// line or `CO` for copy.
  @JsonKey(toJson: _omitEmptyStringList)
  final List<String> aliases;

  /// The risk advertised in help and lists, before any arguments are known.
  @JsonKey(toJson: _riskName)
  final CommandRisk risk;

  /// Risk for one call, when arguments can raise it above [risk].
  @JsonKey(includeToJson: false)
  final CommandRisk Function(Map<String, Object?> args)? riskOf;

  /// What a call with [args] can do. Approval and the script gate use this,
  /// so `edit.apply` with `replace: true` counts as destructive.
  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;
  @JsonKey(includeToJson: false)
  final AiExposure aiExposure;

  /// Icon identifier resolved by the UI layer.
  @JsonKey(includeToJson: false)
  final String? icon;

  /// Chord strings such as `ctrl+shift+p`. The first is shown in the palette;
  /// extras are additional activators (numpad keys, Home).
  @JsonKey(includeToJson: false)
  final List<String> keybindings;

  /// The chord shown in the UI, or null when the command has no keybinding.
  String? get defaultKeybinding =>
      keybindings.isEmpty ? null : keybindings.first;

  /// Context expression that gates availability, for example
  /// `hasSelection && !readOnly`.
  @JsonKey(includeToJson: false)
  final String? when;

  /// The plugin that contributed this command; empty for built-ins.
  @JsonKey(toJson: _omitEmptyString)
  final String extensionId;

  /// Whether pressing Enter on an empty command line repeats it.
  @JsonKey(includeToJson: false)
  final bool repeatable;

  /// Whether the command needs a drawing to act on.
  ///
  /// Host commands such as opening a file, changing preferences or listing
  /// saved extensions still run when every tab is gone. A drawing command may
  /// create a tab instead, so this is about which commands the shell can run
  /// without one, not about whether they mutate geometry.
  @JsonKey(includeToJson: false)
  final bool requiresDrawing;

  bool get isBuiltIn => extensionId.isEmpty;

  /// The tool name advertised to the model. Dots are not accepted by some
  /// providers, so they are normalized to underscores.
  String get toolName => id.replaceAll('.', '_').replaceAll('-', '_');

  /// The JSON Schema for this command's parameters.
  ///
  /// Ad-hoc prompts are never part of a descriptor, so every entry here has a
  /// name; the null check keeps a misdeclared spec out of the schema instead of
  /// emitting a `null` property.
  Map<String, Object?> toolSchema() => InputSpec.schemaFor(params);

  /// The full tool definition handed to the LLM provider.
  Map<String, Object?> toToolDefinition() => {
    'name': toolName,
    'description': description.isEmpty ? title : description,
    'parameters': toolSchema(),
  };

  Map<String, Object?> toJson() => _$CommandDescriptorToJson(this);

  @override
  String toString() => 'CommandDescriptor($id)';
}

List<Map<String, Object?>> _paramsToJson(List<CommandParam> params) =>
    InputSpec.rowsFor(params);

List<String>? _omitEmptyStringList(List<String> values) =>
    values.isEmpty ? null : values;

String _riskName(CommandRisk risk) => risk.name;
