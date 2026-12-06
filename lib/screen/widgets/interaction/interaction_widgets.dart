import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter/widgets.dart';

import '../../../services/command/command_session.dart';
import 'interaction_tools.dart';

/// Answers a declared input without a widget tree.
///
/// Headless tests and the assistant hand-off need the same values but no
/// frames, so they await this shared collector and hand its result back through
/// [CommandSession]. On screen [declaredStepWidget] builds the self-contained
/// widgets instead; both produce the same [CommandStep].
Future<CommandStep> askDeclaredStep(
  CommandSession session,
  InteractionTools tools,
) async {
  final decl = session.step;
  final prompt = decl.description.isEmpty
      ? 'Specify ${decl.name}:'
      : decl.description;
  final anchor = decl.from == null
      ? null
      : session.values.value<Vec2>(decl.from!);
  Object? value;
  switch (decl.kind) {
    case InputKind.point:
      value = await tools.point(
        prompt: prompt,
        anchor: anchor,
        finishable: !decl.required,
      );
    case InputKind.distance:
      value = await tools.distance(
        prompt: prompt,
        anchor: anchor,
        defaultValue: decl.defaultValue as double?,
      );
    case InputKind.angle:
      value = await tools.angle(prompt: prompt, anchor: anchor);
    case InputKind.number:
      value = await tools.number(
        prompt: prompt,
        defaultValue: decl.defaultValue as double?,
      );
    case InputKind.integer:
      value = await tools.integer(
        prompt: prompt,
        defaultValue: decl.defaultValue as int?,
      );
    case InputKind.text:
      value = await tools.text(
        prompt: prompt,
        defaultValue: decl.defaultValue as String?,
      );
    case InputKind.keyword:
      value = await tools.keyword(
        prompt: prompt,
        options: decl.options,
        defaultValue: decl.defaultValue as String?,
      );
    case InputKind.confirm:
      value = await tools.confirm(
        prompt: prompt,
        defaultValue: decl.defaultValue as bool?,
      );
    case InputKind.selection:
      value = await tools.selection(prompt: prompt);
    case InputKind.entity:
      value = (await tools.selection(
        prompt: prompt,
        single: true,
      ))?.firstOrNull;
    case InputKind.window:
      final first = await tools.point(prompt: prompt, anchor: anchor);
      if (first == null) break;
      final second = await tools.point(prompt: prompt, anchor: first);
      if (second != null) value = Bounds2.fromCorners(first, second);
    case InputKind.points:
      final points = <Vec2>[];
      var closed = false;
      var from = anchor;
      while (true) {
        final pick = await tools.pointOrKeyword(
          prompt: prompt,
          anchor: from,
          keywords: const ['Undo', 'Close'],
          finishable: true,
          markers: points,
        );
        if (pick == null) break;
        if (pick.isPoint) {
          points.add(pick.point!);
          from = pick.point;
          continue;
        }
        if (pick.keyword?.toLowerCase() == 'undo') {
          if (points.isNotEmpty) points.removeLast();
          from = points.isEmpty ? anchor : points.last;
          continue;
        }
        if (pick.keyword?.toLowerCase() == 'close') closed = true;
        break;
      }
      if (points.isNotEmpty) value = points;
      if (closed &&
          session.spec.inputs.any((input) => input.name == 'closed')) {
        return CommandStep.values({decl.name: points, 'closed': true});
      }
    case InputKind.json:
      break;
  }
  if (value == null) {
    return decl.required
        ? const CommandStep.cancel()
        : const CommandStep.skip();
  }
  return CommandStep.values({decl.name: value});
}

/// Cancels the current step as soon as it mounts.
class CancelStep extends StatefulWidget {
  const CancelStep(this.session, {super.key});

  final CommandSession session;

  @override
  State<CancelStep> createState() => _CancelStepState();
}

class _CancelStepState extends State<CancelStep> {
  @override
  void initState() {
    super.initState();
    widget.session.submit(const CommandStep.cancel());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Leaves the current step to its default as soon as it mounts.
class SkipStep extends StatefulWidget {
  const SkipStep(this.session, {super.key});

  final CommandSession session;

  @override
  State<SkipStep> createState() => _SkipStepState();
}

class _SkipStepState extends State<SkipStep> {
  @override
  void initState() {
    super.initState();
    widget.session.submit(const CommandStep.skip());
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The default interaction widget for a declared input.
class DeclStepWidget extends StatefulWidget {
  const DeclStepWidget(this.session, this.tools, {super.key});

  final CommandSession session;
  final InteractionTools tools;

  @override
  State<DeclStepWidget> createState() => _DeclStepWidgetState();
}

class _DeclStepWidgetState extends State<DeclStepWidget> {
  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final step = await askDeclaredStep(widget.session, widget.tools);
    if (mounted) widget.session.submit(step);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Runs [onDone] once, for inputs that cannot be asked interactively.
class _Immediate extends StatefulWidget {
  const _Immediate({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_Immediate> createState() => _ImmediateState();
}

class _ImmediateState extends State<_Immediate> {
  @override
  void initState() {
    super.initState();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
