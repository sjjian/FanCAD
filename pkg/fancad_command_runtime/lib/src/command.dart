import 'dart:async';

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:meta/meta.dart';

import 'command_context.dart';
import 'command_result.dart';
import 'command_risk.dart';
import 'input_schema.dart';

export 'command_result.dart' show CommandResult, CommandStatus;
export 'command_risk.dart' show AiExposure, CommandRisk;

/// The handler signature.
typedef CommandHandler =
    FutureOr<CommandResult> Function(CommandContext context);

String? _omitEmptyString(String value) => value.isEmpty ? null : value;

/// A registered command.
///
/// This single declaration is simultaneously a command palette entry, a
/// command-line verb, a keybinding target, a plugin API surface and an AI tool.
/// The values it collects come from one [CommandSpec]; this class only adds the
/// host policy a registry needs to advertise and run it.
@immutable
class CommandDescriptor {
  const CommandDescriptor({
    required this.spec,
    required this.handler,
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

  /// What the command is and which values it needs.
  final CommandSpec spec;

  final CommandHandler handler;

  /// The risk advertised in help and lists, before any arguments are known.
  final CommandRisk risk;

  /// Risk for one call, when arguments can raise it above [risk].
  final CommandRisk Function(Map<String, Object?> args)? riskOf;

  /// What a call with [args] can do. Approval and the script gate use this,
  /// so `edit.apply` with `replace: true` counts as destructive.
  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;

  final AiExposure aiExposure;

  /// Icon identifier resolved by the UI layer.
  final String? icon;

  /// Chord strings such as `ctrl+shift+p`. The first is shown in the palette;
  /// extras are additional activators (numpad keys, Home).
  final List<String> keybindings;

  /// The chord shown in the UI, or null when the command has no keybinding.
  String? get defaultKeybinding =>
      keybindings.isEmpty ? null : keybindings.first;

  /// Context expression that gates availability, for example
  /// `hasSelection && !readOnly`.
  final String? when;

  /// The plugin that contributed this command; empty for built-ins.
  final String extensionId;

  /// Whether pressing Enter on an empty command line repeats it.
  final bool repeatable;

  /// Whether the command needs a drawing to act on.
  ///
  /// Host commands such as opening a file, changing preferences or listing
  /// saved extensions still run when every tab is gone. A drawing command may
  /// create a tab instead, so this is about which commands the shell can run
  /// without one, not about whether they mutate geometry.
  final bool requiresDrawing;

  /// Dotted, namespaced identifier, for example `draw.line`.
  String get id => spec.id;

  /// Human-readable name for the palette.
  String get title => spec.title;

  String get category => spec.category;

  /// Longer explanation. Doubles as the tool description sent to the model, so
  /// it should read as instructions rather than as UI copy.
  String get description => spec.description;

  /// Command-line abbreviations, mirroring AutoCAD's aliases such as `L` for
  /// line or `CO` for copy.
  List<String> get aliases => spec.aliases;

  /// The values the command collects, in declaration order.
  List<InputDecl> get inputs => spec.inputs;

  bool get isBuiltIn => extensionId.isEmpty;

  /// The tool name advertised to the model. Dots are not accepted by some
  /// providers, so they are normalized to underscores.
  String get toolName => id.replaceAll('.', '_').replaceAll('-', '_');

  /// The JSON Schema for this command's parameters.
  Map<String, Object?> toolSchema() => inputSchemaFor(inputs);

  /// The full tool definition handed to the LLM provider.
  Map<String, Object?> toToolDefinition() => {
    'name': toolName,
    'description': description.isEmpty ? title : description,
    'parameters': toolSchema(),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    if (_omitEmptyString(description) case final value?) 'description': value,
    'params': inputRowsFor(inputs),
    if (aliases.isNotEmpty) 'aliases': aliases,
    'risk': risk.name,
    if (_omitEmptyString(extensionId) case final value?) 'extensionId': value,
  };

  @override
  String toString() => 'CommandDescriptor($id)';
}
