import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

import 'command_base.dart';

/// A command written against the declaration convention.
///
/// Two parts only: [spec] says which values it needs, [execute] does the work
/// once they are all there. The class never asks a question — a person answers
/// at the crosshair through [CommandChain], a tool call answers with arguments,
/// and both end at the same [execute].
///
/// [run] is the universal entry every channel already reaches:
///
/// ```dart
/// await command.run(context);          // what a caller supplies, then the
///                                      // screen's interaction for the rest
/// await command.chain(context)         // what a caller that has every value
///     .add(center).add(radius).run();  // does, with no interaction at all
/// ```
abstract class Command {
  const Command();

  /// Identity and the values it needs, in the order they are collected.
  CommandSpec get spec;

  /// The effect. Every declared value is present and typed; nothing here may
  /// prompt.
  Future<CommandResult> execute(CommandRun run, CommandContext context);

  String get id => spec.id;
  String get title => spec.title;
  String get category => spec.category;
  String get description => spec.description;
  List<String> get aliases => spec.aliases;

  CommandRisk get risk => CommandRisk.edit;

  /// Risk for one call. Override when an argument makes the call worse than
  /// [risk], for example erasing everything first.
  CommandRisk riskFor(Map<String, Object?> args) => risk;
  AiExposure get aiExposure => AiExposure.tool;
  String? get icon => null;
  bool get repeatable => true;

  /// Whether this command can run with no drawing open.
  bool get requiresDrawing => true;

  /// Binds this command to [context] so values can be appended and run.
  ///
  /// A run whose host supplies [CommandContext.collectStep] lets the screen's
  /// interaction widget answer missing values; a headless run has none and
  /// only uses the caller's arguments.
  CommandChain chain(CommandContext context) => CommandChain(
    spec,
    context,
    execute,
    args: context.args,
  );

  Future<CommandResult> run(CommandContext context) => chain(context).collect();

  CommandDescriptor toDescriptor() => CommandDescriptor(
    spec: spec,
    risk: risk,
    riskOf: riskFor,
    aiExposure: aiExposure,
    icon: icon,
    repeatable: repeatable,
    requiresDrawing: requiresDrawing,
    keybindings: switch (this) {
      final CommandKeybindings keys => keys.keybindings,
      _ => const [],
    },
    handler: run,
  );
}
