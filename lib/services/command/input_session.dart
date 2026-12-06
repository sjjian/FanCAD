import 'dart:async';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_command/host.dart';

import '../command_line.dart';
import 'input_state.dart';

/// One command's wait for a value on one drawing tab.
///
/// A prompt is offered to the pointer and to the keyboard at the same time, and
/// whichever answers first wins while the other is torn down. Doing this in one
/// place matters: a leaked prompt tool would keep swallowing clicks after its
/// command had finished, which is the kind of bug that makes an application feel
/// haunted. The prompt itself is registered per tab, so a drawing that is not
/// on screen cannot answer it.
class InputSession {
  InputSession({
    required this.tabId,
    required this.commandLine,
    required this.state,
    this.controller,
  }) {
    state.bindSink((view) => controller?.updateInput(view));
  }

  /// Drawing tab this session belongs to.
  final String tabId;

  final CommandLineNotifier commandLine;

  /// What the hub shows for the current prompt.
  final InputState state;

  /// Reports the prompt state to the command controller, when one owns it.
  final CommandController? controller;

  /// The request this session is currently offering, if any.
  PendingEntry? _entry;

  /// Registers [entry] as this tab's outstanding prompt.
  Future<Object?> request(PendingEntry entry) {
    _entry = entry;
    entry.state = state;
    state.bindAcceptance((text) => _canAccept(entry, text));
    // A value derived from the selection starts in the field but is still just
    // an answer to confirm with Enter. The list stays closed until asked for.
    final prefill = entry.candidates?.initialValue ?? '';
    state.begin(
      canAccept: _canAccept(entry, prefill),
      candidates: entry.candidates,
      text: prefill,
    );
    if (prefill.isNotEmpty) commandLine.offerInput(prefill);
    return commandLine.request(entry, tabId: tabId).whenComplete(() {
      if (!identical(_entry, entry)) return;
      _entry = null;
      state.reset();
    });
  }

  /// Re-validates the typed text for the Enter button and the inline error.
  ///
  /// The list opens on the first edit; a command's own validator still decides
  /// whether the highlighted row is an acceptable answer.
  void updateText(String text) {
    final entry = _entry;
    if (entry == null) {
      state.reset();
      return;
    }
    state.updateQuery(text);
  }

  /// Mirrors text the field already shows, such as a prefill, without opening
  /// the candidate list.
  void syncText(String text) {
    if (_entry == null) {
      state.reset();
      return;
    }
    state.syncText(text);
  }

  static bool _canAccept(PendingEntry entry, String text) {
    if (text.trim().isEmpty && entry.allowFinish) return true;
    return entry.accept(text) != null;
  }

  /// Updates this tab's idle prompt without touching another drawing.
  void setStatus(String message) {
    commandLine.setStatus(message, tabId: tabId);
    controller?.setStatus(message);
  }

  /// Drops the outstanding prompt, as a superseded input does.
  void cancel([String reason = 'Superseded']) =>
      commandLine.cancelPendingFor(tabId, reason);

  /// Awaits the first of two sources to produce a value.
  ///
  /// Both sources are always started, and the loser is always torn down. A
  /// `CommandCancelled` on the winning branch is reported through
  /// [onCancelled] and becomes a null value; any other error is rethrown.
  Future<T?> race<T>({
    required Future<T> Function() fromPointer,
    required Future<Object?> fromKeyboard,
    required T? Function(Object? value) convert,
    required void Function() onAbandonPointer,
    void Function()? onCancelled,
  }) async {
    // Capture the request before awaiting: its completion clears [_entry], and
    // cleanup must still know which prompt belongs to this race.
    final pending = _entry;
    final pointer = fromPointer();
    // Errors on the losing branch are expected (they are how cancellation is
    // signalled) and must not surface as unhandled asynchronous errors.
    final pointerGuarded = pointer.then<_Outcome<T>>(
      _Outcome.value,
      onError: (Object error) => _Outcome<T>.error(error),
    );
    final keyboardGuarded = fromKeyboard.then<_Outcome<T>>(
      (value) => _Outcome.value(convert(value)),
      onError: (Object error) => _Outcome<T>.error(error),
    );

    final first = await Future.any([pointerGuarded, keyboardGuarded]);

    // Tear down whichever source did not win. Only this session's own prompt is
    // dropped: the tab may already be waiting on a newer command.
    onAbandonPointer();
    if (identical(_entry, pending)) _entry = null;
    state.reset();
    if (pending != null) {
      commandLine.cancelPendingEntry(pending, 'Superseded');
    } else {
      cancel('Superseded');
    }
    // Drain the loser so its error, if any, is observed.
    unawaited(pointerGuarded.then((_) {}));
    unawaited(keyboardGuarded.then((_) {}));

    if (first.hasError) {
      final error = first.error;
      if (error is CommandCancelled) {
        onCancelled?.call();
        return null;
      }
      throw error!;
    }
    return first.value;
  }
}

/// A completed-or-failed result, so both branches of a race can be awaited
/// without either throwing before the other has been observed.
class _Outcome<T> {
  const _Outcome.value(this.value) : error = null;
  const _Outcome.error(this.error) : value = null;

  final T? value;
  final Object? error;

  bool get hasError => error != null;
}
