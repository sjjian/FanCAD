import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../l10n/l10n.dart';
import 'command_host.dart';

export '../l10n/l10n.dart';
export 'command_host.dart';

/// A built-in command.
///
/// A command holds the host capabilities it needs as constructor
/// dependencies. Execution receives the drawing and the decoded parameters,
/// nothing else. There is no interaction state here: collecting values is the
/// UI's job before the call.
abstract class Command extends CommandDefinition {
  const Command({this.host});

  /// Shell capabilities, when this command needs any.
  final CommandHost? host;

  /// The shell, or a headless no-op host when none was injected.
  CommandHost get shell => host ?? CommandHost.none;

  /// Copy in the host's UI language.
  AppLocalizations get l10n => l10nForLanguage(shell.locale);
}

/// Runs one command edit and records who made it.
///
/// Commands call this instead of [DocumentSession.edit] so history attribution
/// and the locked-layer note keep working without a per-call context object.
CommittedTransaction? editCommand(
  DocumentSession session,
  CommandParams params,
  String label,
  void Function(Transaction transaction) body,
) => session.edit(label, body, source: params.source);

/// Decodes a caller argument map into declared parameters.
CommandParams decodeCommandParams(
  CommandDefinition definition,
  Map<String, Object?> args, {
  required ChangeSource source,
  required bool interactive,
}) {
  final values = <String, Object?>{};
  for (final input in definition.inputs) {
    if (!args.containsKey(input.name)) continue;
    final base = input.from == null ? null : values[input.from!] as Vec2?;
    final value = decodeInputValue(args[input.name], input, base: base);
    if (value != null) values[input.name] = value;
  }
  return CommandParams(
    values: values,
    source: source,
    interactive: interactive,
  );
}

/// The first required parameter the caller did not supply.
InputDecl? firstMissingInput(
  CommandDefinition definition,
  CommandParams params,
) {
  for (final input in definition.inputs) {
    if (input.required && !params.has(input.name)) return input;
  }
  return null;
}
