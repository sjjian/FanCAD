import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:flutter/widgets.dart';

import '../../../services/command/command_session.dart';
import 'interaction_tools.dart';

/// Builds one command's interaction widget.
typedef CommandInteractionBuilder =
    Widget Function(CommandSession session, InteractionTools tools);

/// The mount point for a command's interaction.
///
/// A command interaction is a widget: it owns its own sequence, previews and
/// looping, and hands the result back through [CommandSession]. Nothing here
/// knows the command runtime, the chain or the registry.
abstract class CommandInteractionWidget extends StatefulWidget {
  const CommandInteractionWidget(this.session, this.tools, {super.key});

  final CommandSession session;
  final InteractionTools tools;
}

/// Runs [collect] once when the widget mounts and submits its step.
abstract class CommandInteractionState<T extends CommandInteractionWidget>
    extends State<T> {
  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    CommandStep step;
    try {
      step = await collect(
        widget.session.values,
        widget.session.step,
        widget.tools,
      );
    } on Object {
      step = const CommandStep.cancel();
    }
    if (!mounted) return;
    widget.session.submit(step);
  }

  /// Wraps one prompt result as the step for the current input.
  Future<CommandStep> stepOf(
    Future<Object?> result, {
    Map<String, Object?> extras = const {},
  }) async {
    final value = await result;
    return commandStep(value, extras: extras);
  }

  /// Wraps an already resolved prompt value as the step for the current input.
  CommandStep commandStep(
    Object? value, {
    Map<String, Object?> extras = const {},
  }) {
    final decl = widget.session.step;
    if (value == null) {
      return decl.required
          ? const CommandStep.cancel()
          : const CommandStep.skip();
    }
    return CommandStep.values({decl.name: value}, extras);
  }

  /// Asks for the current input and returns what the runtime should apply.
  Future<CommandStep> collect(
    CommandRun values,
    InputDecl decl,
    InteractionTools tools,
  );

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Collects values for one step without the runtime's chain.
///
/// Interaction widgets start at [current] and append in declaration order,
/// which is the same order the command declared them.
class StepBuilder {
  StepBuilder(this.spec, this.current);

  final CommandSpec spec;
  final InputDecl current;

  final Map<String, Object?> _values = {};
  final Map<String, Object?> _extras = {};
  int? _cursor;

  int get _start {
    final found = _cursor;
    if (found != null) return found;
    final index = spec.inputs.indexWhere((input) => input.name == current.name);
    return index < 0 ? 0 : index;
  }

  /// Records [value] for the next declared input.
  StepBuilder add(Object? value) {
    final index = _start;
    if (index >= spec.inputs.length) {
      throw StateError('${spec.id} has no input left to fill.');
    }
    _values[spec.inputs[index].name] = value;
    _cursor = index + 1;
    return this;
  }

  /// Records a value the command reads but did not declare.
  StepBuilder extra(String name, Object? value) {
    _extras[name] = value;
    return this;
  }

  CommandStep build() => CommandStep.values(_values, _extras);
}
