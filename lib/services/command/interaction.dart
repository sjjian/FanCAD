import 'dart:async';
import 'dart:math' as math;

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../models/command_interaction.dart';

part 'interaction.g.dart';

/// The one interaction a drawing tab is answering, if any.
///
/// The state is immutable and screen-only: hub, guide and canvas subscribe to
/// slices of it and send events back here. The runtime only sees the
/// [CommandStep] this notifier completes with.
@riverpod
class TabInteraction extends _$TabInteraction {
  Completer<CommandStep>? _done;

  @override
  InteractionModel? build(String tabId) {
    ref.onDispose(() {
      final done = _done;
      _done = null;
      if (done != null && !done.isCompleted) {
        done.complete(const CommandStep.cancel());
      }
    });
    return null;
  }

  /// Starts [model] and returns the step the runtime is waiting for.
  ///
  /// A step that was still waiting is cancelled: one tab answers one question
  /// at a time.
  Future<CommandStep> begin(InteractionModel model) {
    final previous = _done;
    _done = null;
    state = null;
    if (previous != null && !previous.isCompleted) {
      previous.complete(const CommandStep.cancel());
    }
    final done = Completer<CommandStep>();
    _done = done;
    state = model;
    return done.future;
  }

  /// Writes what the hub field currently holds.
  void updateText(String text, {bool? canAccept}) {
    final model = state;
    if (model == null) return;
    final header = interactionHeaderOf(model)!.copyWith(error: null);
    state = switch (model) {
      TextInteractionModel() => model.copyWith(
        text: text,
        canAccept: canAccept ?? model.canAccept,
        header: header,
      ),
      NumberInteractionModel() => model.copyWith(
        text: text,
        canAccept: canAccept ?? model.canAccept,
        header: header,
      ),
      IntegerInteractionModel() => model.copyWith(
        text: text,
        canAccept: canAccept ?? model.canAccept,
        header: header,
      ),
      KeywordInteractionModel() => model.copyWith(
        text: text,
        canAccept: canAccept ?? model.canAccept,
        header: header,
      ),
      ConfirmInteractionModel() => model.copyWith(
        text: text,
        canAccept: canAccept ?? model.canAccept,
        header: header,
      ),
      _ => model,
    };
  }

  /// Shows a validation error from the hub.
  void reject(String message) {
    final model = state;
    if (model == null) return;
    final header = interactionHeaderOf(model)!.copyWith(error: message);
    state = withInteractionHeader(model, header);
  }

  /// Completes the step with [value], or skips/cancels when it is null.
  void accept(Object? value) {
    final model = state;
    if (model == null) return;
    final decl = interactionHeaderOf(model)!.step;
    if (value == null) {
      _complete(
        decl.required ? const CommandStep.cancel() : const CommandStep.skip(),
      );
      return;
    }
    final resolved = decl.kind == InputKind.entity && value is List<int>
        ? value.firstOrNull
        : value;
    _complete(CommandStep.values({decl.name: resolved}));
  }

  void skip() => _complete(const CommandStep.skip());

  void cancel() => _complete(const CommandStep.cancel());

  /// A point landed on the canvas.
  void pick(Vec2 point) {
    final model = state;
    switch (model) {
      case PointInteractionModel():
        accept(point);
      case DistanceInteractionModel(:final anchor):
        if (anchor == null) return;
        accept(anchor.distanceTo(point));
      case AngleInteractionModel(:final anchor):
        if (anchor == null) return;
        final delta = point - anchor;
        accept(math.atan2(delta.y, delta.x) * 180 / math.pi);
      case WindowInteractionModel(first: null):
        state = model.copyWith(first: point);
      case WindowInteractionModel(:final first):
        if (first == null) return;
        accept(Bounds2.fromCorners(first, point));
      case PointRunInteractionModel(:final points, :final closeable):
        final next = [...points, point];
        state = model.copyWith(
          points: next,
          canClose: closeable && next.length >= 3,
          canFinish: next.length >= 2,
        );
      default:
        return;
    }
  }

  /// Drops the last vertex of a run.
  void undo() {
    final model = state;
    if (model is! PointRunInteractionModel || model.points.isEmpty) return;
    final points = model.points.sublist(0, model.points.length - 1);
    state = model.copyWith(
      points: points,
      canClose: model.closeable && points.length >= 3,
      canFinish: points.length >= 2,
    );
  }

  /// Seals a run back to its first vertex.
  void close() {
    final model = state;
    if (model is! PointRunInteractionModel || !model.canClose) return;
    final decl = interactionHeaderOf(model)!.step;
    _complete(
      CommandStep.values({
        decl.name: model.points,
        'closed': true,
      }),
    );
  }

  /// Ends a run with the vertices collected so far.
  void finish() {
    final model = state;
    if (model is! PointRunInteractionModel) return;
    if (!model.canFinish) {
      cancel();
      return;
    }
    final decl = interactionHeaderOf(model)!.step;
    _complete(CommandStep.values({decl.name: model.points}));
  }

  /// A guide option was chosen.
  void option(String keyword) {
    final model = state;
    if (model is PointRunInteractionModel) {
      switch (keyword.toLowerCase()) {
        case 'undo':
          undo();
          return;
        case 'close':
          close();
          return;
        case 'finish':
          finish();
          return;
      }
    }
    accept(keyword);
  }

  /// Reports the live selection for a selection step.
  void selectionChanged(List<int> ids, bool canAccept) {
    final model = state;
    if (model is! SelectionInteractionModel) return;
    state = model.copyWith(
      ids: ids,
      count: ids.length,
      canAccept: canAccept,
    );
  }

  void _complete(CommandStep step) {
    final done = _done;
    _done = null;
    state = null;
    if (done != null && !done.isCompleted) done.complete(step);
  }
}
