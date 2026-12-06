import 'package:fancad/fancad.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

InputState promptState() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container.read(inputStateProvider('test').notifier);
}

void main() {
  InputCandidates names() => InputCandidates(
    source: () => const [
      InputCandidate(value: 'PANEL', label: 'PANEL'),
      InputCandidate(value: 'PART', label: 'PART', current: true),
      InputCandidate(value: 'PLATE', label: 'PLATE'),
    ],
  );

  test(
    'candidates stay closed until asked for, with the current row first',
    () {
      final state = promptState()
        ..bindAcceptance((text) => text == 'PART')
        ..begin(candidates: names());
      expect(state.candidatesOpen, isFalse);
      expect(state.canAccept, isFalse);

      state.openCandidates();
      expect(state.candidatesOpen, isTrue);
      expect(state.candidates.first.value, 'PART');
      expect(state.highlightedCandidate?.value, 'PART');
      expect(state.canAccept, isTrue);
    },
  );

  test(
    'typing filters, arrows move, Escape hides and Enter can still accept',
    () {
      final state = promptState()
        ..bindAcceptance((text) => text == 'PART' || text == 'PANEL')
        ..begin(candidates: names());
      state.updateQuery('PA');
      expect(state.candidates.map((item) => item.value), ['PART', 'PANEL']);

      state.moveCandidate(1);
      expect(state.highlightedCandidate?.value, 'PANEL');
      expect(state.canAccept, isTrue);

      state.closeCandidates();
      expect(state.candidatesOpen, isFalse);
      expect(state.canAccept, isFalse, reason: 'PA is not an exact name');

      state.updateQuery('PART');
      expect(state.canAccept, isTrue);
    },
  );

  test('a highlighted row the command rejects keeps Enter hidden', () {
    final state = promptState()
      ..bindAcceptance((text) => text == 'PART')
      ..begin(candidates: names());
    state.openCandidates();
    expect(state.highlightedCandidate?.value, 'PART');
    expect(state.canAccept, isTrue);

    state.moveCandidate(1);
    expect(state.highlightedCandidate?.value, 'PANEL');
    expect(state.canAccept, isFalse);
  });

  test('a query with no row still shows the list but cannot be accepted', () {
    final state = promptState()
      ..bindAcceptance((_) => false)
      ..begin(candidates: names());
    state.updateQuery('ZZZ');
    expect(state.candidatesOpen, isTrue);
    expect(state.candidates, isEmpty);
    expect(state.highlightedCandidate, isNull);
    expect(state.canAccept, isFalse);

    state.reject('No match for "ZZZ".');
    expect(state.error, 'No match for "ZZZ".');

    state.reset();
    expect(state.candidatesOpen, isFalse);
    expect(state.hasCandidateSource, isFalse);
    expect(state.error, isNull);
  });
}
