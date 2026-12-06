import 'package:meta/meta.dart';

/// What one interaction produced.
///
/// The screen owns the asking; this is the only thing it hands back. The
/// command runtime applies the step to its run, so an interaction never needs
/// the chain, the registry or the command itself.
@immutable
sealed class CommandStep {
  const CommandStep();

  /// Values collected by this step, keyed by [CommandSpec] input name.
  ///
  /// Usually one entry, but a vertex loop or a block insert can return several
  /// declared values at once.
  const factory CommandStep.values(
    Map<String, Object?> values, [
    Map<String, Object?> extras,
  ]) = CommandStepValues;

  /// The interaction deliberately left the current input to its default.
  const factory CommandStep.skip() = CommandStepSkip;

  /// The person cancelled, or the interaction could not collect the value.
  const factory CommandStep.cancel() = CommandStepCancel;
}

/// Values an interaction collected.
final class CommandStepValues extends CommandStep {
  const CommandStepValues(this.values, [this.extras = const {}]);

  final Map<String, Object?> values;

  /// Values the interaction collected but did not advertise.
  final Map<String, Object?> extras;
}

/// The interaction left the current input unsupplied.
final class CommandStepSkip extends CommandStep {
  const CommandStepSkip();
}

/// The interaction ended without a value.
final class CommandStepCancel extends CommandStep {
  const CommandStepCancel();
}
