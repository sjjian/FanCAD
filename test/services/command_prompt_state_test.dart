import 'package:fancad/fancad.dart';
import 'package:fancad_command/fancad_command.dart';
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
    final state = CommandPromptState(inputId: 'test');
    addTearDown(state.dispose);
    return state;
  }

  test(
    'candidates stay closed until asked for, with the current row first',
    () {
      final state = prompt()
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
      final state = prompt()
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
    final state = prompt()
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
    final state = prompt()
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

  test('the prompt message lives with the input state', () {
    final state = prompt();
    expect(state.prompt, isNull);

    const view = CommandPromptView(
      message: 'Point:',
      keywords: ['Finish'],
      allowFinish: true,
    );
    state.openPrompt(view);
    expect(state.prompt, view);

    state.reset();
    expect(state.prompt, isNull);
    expect(state.view, const CommandInputView());
  });

  test('listeners and the change stream publish the current view', () {
    final state = prompt()..bindAcceptance((_) => false);
    final views = <CommandInputView>[];
    final changes = state.changes.listen(views.add);
    addTearDown(changes.cancel);

    var notified = 0;
    void listener() => notified++;
    state.addListener(listener);
    addTearDown(() => state.removeListener(listener));

    state.begin(candidates: names(), text: 'PA');
    expect(notified, 1);
    expect(views.last.text, 'PA');

    state.updateQuery('PART');
    expect(notified, 2);
    expect(views.last.text, 'PART');
    expect(views.last.canAccept, isFalse);
  });
}
