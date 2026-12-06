import 'dart:async';

import '../spec/command_run.dart';
import '../spec/command_spec.dart';
import '../spec/input_decl.dart';
import 'command_chain.dart';
import 'command_context.dart';
import 'command_result.dart';
import 'command_risk.dart';

/// A registered command: what it needs, what it does, and how hosts treat it.
///
/// Commands extend this class directly. There is no second descriptor layer:
/// the registry stores the definition, and the UI, CLI and tool catalogs
/// project only the fields they need.
abstract class CommandDefinition {
  const CommandDefinition();

  /// Identity and the values this command needs, in collection order.
  CommandSpec get spec;

  /// The effect. Every declared value is present and typed; this method must
  /// never ask a question.
  Future<CommandResult> execute(CommandRun run, CommandContext context);

  CommandRisk get risk => CommandRisk.edit;

  /// Risk for one call, when an argument makes it worse than [risk].
  CommandRisk riskFor(Map<String, Object?> args) => risk;

  AiExposure get aiExposure => AiExposure.tool;
  String? get icon => null;
  List<String> get keybindings => const [];

  String? get defaultKeybinding =>
      keybindings.isEmpty ? null : keybindings.first;
  bool get repeatable => true;
  bool get requiresDrawing => true;

  /// Context expression that gates availability, when the host supports it.
  String? get when => null;

  /// Plugin that contributed this command; empty for built-ins.
  String get extensionId => '';

  String get id => spec.id;
  String get title => spec.title;
  String get category => spec.category;
  String get description => spec.description;
  List<String> get aliases => spec.aliases;
  List<InputDecl> get inputs => spec.inputs;

  String get toolName => id.replaceAll('.', '_').replaceAll('-', '_');

  CommandChain chain(
    CommandContext context, {
    Map<String, Object?> args = const {},
  }) => CommandChain(this, context, args: args);

  Future<CommandResult> run(CommandContext context) {
    final filled = chain(context).readArguments();
    final missing = filled.next;
    if (missing != null) {
      return Future.value(
        CommandResult.failed('${spec.title} needs ${missing.name}.'),
      );
    }
    return filled.run();
  }
}

/// A definition backed by a closure.
///
/// Saved extensions and tests need a registered command without a class of
/// their own. Built-ins extend [CommandDefinition] directly.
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
    this.when,
    this.extensionId = '',
  });

  @override
  final CommandSpec spec;

  final FutureOr<CommandResult> Function(CommandContext context) handler;

  @override
  final CommandRisk risk;

  @override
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
  final String? when;

  @override
  final String extensionId;

  @override
  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async =>
      handler(context);
}
