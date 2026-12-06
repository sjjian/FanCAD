import 'dart:async';

import '../spec/command_run.dart';
import '../spec/command_step.dart';
import '../spec/input_decl.dart';
import 'package:fancad_core/fancad_core.dart';

import 'command_context.dart';
import 'command_result.dart';
import 'input_codec.dart';

/// A value the chain refused.
///
/// Thrown by [CommandChain.add], so a caller that supplied a bad answer can
/// ask again without the chain having moved.
class InputRejected implements Exception {
  const InputRejected(this.message);

  final String message;

  @override
  String toString() => 'InputRejected($message)';
}

/// A declaration plus the values collected for it so far.
///
/// This is the one interface every channel uses: the screen's interaction
/// widget hands back a [CommandStep], a tool call supplies arguments, and both
/// end at the same values. This class is the upper layer that turns either into
/// a [CommandRun] and executes the command.
final class CommandChain {
  CommandChain(
    this.spec,
    this.context,
    this.execute, {
    CommandRun? run,
    Map<String, Object?> args = const {},
  }) : data = run ?? CommandRun(spec),
       _args = args;

  /// What the command asks for, in the order the values are collected.
  final CommandSpec spec;

  /// Document and host the finished run executes against.
  final CommandContext context;

  /// The effect. Called once, when every declared value is present.
  final Future<CommandResult> Function(CommandRun run, CommandContext context)
  execute;

  /// Declared inputs and the values collected so far.
  final CommandRun data;

  /// Raw caller arguments, decoded the first time the chain is read.
  final Map<String, Object?> _args;

  /// The next input that still needs a value, or null when complete.
  ///
  /// Missing values are found by name, not by position, so a caller may supply
  /// `radius` alone and the chain still asks for `center` first. A run with no
  /// interaction leaves optional values to the declaration's default; an
  /// assistant run asks for required values and for geometry marked
  /// [InputDecl.handOff].
  InputDecl? get next {
    for (final input in spec.inputs) {
      if (data.has(input.name) || skipped.contains(input.name)) continue;
      if (context.collectStep == null) {
        if (!input.required) continue;
        return input;
      }
      if (!context.isInteractive &&
          !input.required &&
          !(context.canHandOff && input.handOff)) {
        continue;
      }
      return input;
    }
    return null;
  }

  bool get isComplete => next == null;

  /// Names the interaction deliberately left to the caller's default.
  ///
  /// A skipped value stays absent, unlike [add] with null: a command that
  /// asks `has(name)` keeps seeing the field as unsupplied.
  Set<String> get skipped => switch (data.extras['__skipped']) {
    final Set<String> names => names,
    _ => const <String>{},
  };

  /// Leaves [next] to the command's default without recording a value.
  CommandChain skip() {
    final decl = next;
    if (decl == null) {
      throw StateError('${spec.id} already has all its values');
    }
    return CommandChain(
      spec,
      context,
      execute,
      run: CommandRun(spec, data.values, {
        ...data.extras,
        '__skipped': {...skipped, decl.name},
      }),
      args: _args,
    );
  }

  /// The point the next value is measured from, when it declares one.
  Vec2? get anchor {
    final from = next?.from;
    return from == null ? null : data.value<Vec2>(from);
  }

  /// Appends [raw] as the next declared value.
  ///
  /// Accepts the typed value a widget returns, the tagged JSON wire form, and
  /// the text token a command line produces. A rejected value throws
  /// [InputRejected] and leaves this chain unchanged.
  CommandChain add(Object? raw) {
    final decl = next;
    if (decl == null) {
      throw StateError('${spec.id} already has all its values');
    }
    final value = decodeInputValue(raw, decl, base: anchor);
    if (value == null && decl.required) {
      throw InputRejected('${spec.title} needs ${decl.name}.');
    }
    return _with(decl, value);
  }

  /// Records a value the interaction collected but did not advertise.
  CommandChain addExtra(String name, Object? value) => CommandChain(
    spec,
    context,
    execute,
    run: CommandRun(spec, data.values, {...data.extras, name: value}),
    args: _args,
  );

  /// Executes the command when every value is present.
  ///
  /// An incomplete chain reports what is missing instead of throwing, because
  /// the caller may be a tool call that can supply it on the next attempt.
  Future<CommandResult> run() {
    final decl = next;
    if (decl != null) {
      return Future.value(
        CommandResult.failed('${spec.title} needs ${decl.name}.'),
      );
    }
    return execute(data, context);
  }

  /// Fills the chain from the caller's arguments, then asks for the rest.
  Future<CommandResult> collect() async {
    var chain = readArguments();
    while (true) {
      final decl = chain.next;
      if (decl == null) return execute(chain.data, context);
      final collector = context.collectStep;
      if (collector == null) {
        return const CommandResult.cancelled();
      }
      final step = await collector(chain.data, decl);
      switch (step) {
        case null:
        case CommandStepCancel():
          return const CommandResult.cancelled();
        case CommandStepSkip():
          chain = chain.skip();
        case CommandStepValues(:final values, :final extras):
          final advanced = chain._applyStep(decl, values, extras);
          if (advanced == null) return const CommandResult.cancelled();
          chain = advanced;
      }
    }
  }

  /// Takes every value the caller already supplied, in declaration order.
  CommandChain readArguments() {
    var chain = this;
    for (final decl in spec.inputs) {
      if (!_args.containsKey(decl.name)) continue;
      final value = decodeInputValue(_args[decl.name], decl);
      if (value == null) continue;
      chain = chain._with(decl, value);
    }
    return chain;
  }

  /// Applies one interaction step to the run.
  ///
  /// Returns null when the step made no progress, so a misbehaving widget
  /// cannot leave the collector waiting forever.
  CommandChain? _applyStep(
    InputDecl current,
    Map<String, Object?> values,
    Map<String, Object?> extras,
  ) {
    var chain = this;
    var progressed = false;
    for (final entry in values.entries) {
      final decl = _declNamed(entry.key);
      if (decl == null) {
        chain = chain.addExtra(entry.key, entry.value);
        progressed = true;
        continue;
      }
      if (entry.value == null) {
        if (decl.required) return null;
        chain = chain._with(decl, null);
        progressed = true;
        continue;
      }
      final decoded = decodeInputValue(
        entry.value,
        decl,
        base: chain.data.value<Vec2>(decl.from ?? ''),
      );
      if (decoded == null) {
        if (decl.required) return null;
        continue;
      }
      chain = chain._with(decl, decoded);
      progressed = true;
    }
    for (final entry in extras.entries) {
      chain = chain.addExtra(entry.key, entry.value);
      progressed = true;
    }
    if (!progressed &&
        !chain.data.has(current.name) &&
        !chain.skipped.contains(current.name)) {
      return null;
    }
    return chain;
  }

  InputDecl? _declNamed(String name) {
    for (final decl in spec.inputs) {
      if (decl.name == name) return decl;
    }
    return null;
  }

  CommandChain _with(InputDecl decl, Object? value) => CommandChain(
    spec,
    context,
    execute,
    run: CommandRun(spec, {...data.values, decl.name: value}, data.extras),
    args: _args,
  );
}
