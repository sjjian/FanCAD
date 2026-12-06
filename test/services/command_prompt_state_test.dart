import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad/models/command_interaction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  InputCandidates names() => InputCandidates(
    source: () => const [
      InputCandidate(value: 'PANEL', label: 'PANEL'),
      InputCandidate(value: 'PART', label: 'PART', current: true),
      InputCandidate(value: 'PLATE', label: 'PLATE'),
    ],
  );

  CommandPromptState prompt() {
    final state = CommandPromptState();
    addTearDown(state.dispose);
    return state;
  }

  test(
    'candidates stay closed until asked for, with the current row first',
    () {
      final state = prompt()
        ..bindAcceptance((text) => text == 'PART')
        ..begin(candidates: names());
      expect(state.view.candidatesOpen, isFalse);
      expect(state.view.canAccept, isFalse);

      state.openCandidates();
      expect(state.view.candidatesOpen, isTrue);
      expect(state.view.candidates.first.value, 'PART');
      expect(state.view.highlightedCandidate?.value, 'PART');
      expect(state.view.canAccept, isTrue);
    },
  );

  test(
    'typing filters, arrows move, Escape hides and Enter can still accept',
    () {
      final state = prompt()
        ..bindAcceptance((text) => text == 'PART' || text == 'PANEL')
        ..begin(candidates: names());
      state.updateQuery('PA');
      expect(state.view.candidates.map((item) => item.value), [
        'PART',
        'PANEL',
      ]);

      state.moveCandidate(1);
      expect(state.view.highlightedCandidate?.value, 'PANEL');
      expect(state.view.canAccept, isTrue);

      state.closeCandidates();
      expect(state.view.candidatesOpen, isFalse);
      expect(state.view.canAccept, isFalse, reason: 'PA is not an exact name');

      state.updateQuery('PART');
      expect(state.view.canAccept, isTrue);
    },
  );

  test('a highlighted row the command rejects keeps Enter hidden', () {
    final state = prompt()
      ..bindAcceptance((text) => text == 'PART')
      ..begin(candidates: names());
    state.openCandidates();
    expect(state.view.highlightedCandidate?.value, 'PART');
    expect(state.view.canAccept, isTrue);

    state.moveCandidate(1);
    expect(state.view.highlightedCandidate?.value, 'PANEL');
    expect(state.view.canAccept, isFalse);
  });

  test('a query with no row still shows the list but cannot be accepted', () {
    final state = prompt()
      ..bindAcceptance((_) => false)
      ..begin(candidates: names());
    state.updateQuery('ZZZ');
    expect(state.view.candidatesOpen, isTrue);
    expect(state.view.candidates, isEmpty);
    expect(state.view.highlightedCandidate, isNull);
    expect(state.view.canAccept, isFalse);

    state.reject('No match for "ZZZ".');
    expect(state.view.error, 'No match for "ZZZ".');

    state.reset();
    expect(state.view.candidatesOpen, isFalse);
    expect(state.view.hasCandidateSource, isFalse);
    expect(state.view.error, isNull);
  });

  test('listeners publish the current view', () {
    final state = prompt()..bindAcceptance((_) => false);
    var notified = 0;
    void listener() => notified++;
    state.addListener(listener);
    addTearDown(() => state.removeListener(listener));

    state.begin(candidates: names(), text: 'PA');
    expect(notified, 1);
    expect(state.view.text, 'PA');

    state.updateQuery('PART');
    expect(notified, 2);
    expect(state.view.text, 'PART');
    expect(state.view.canAccept, isFalse);
  });
}
