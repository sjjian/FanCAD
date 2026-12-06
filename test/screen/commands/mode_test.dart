import 'package:fancad/models/command_session.dart';
import 'package:fancad/screen/commands/mode.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/workspace.dart';

CommandSessionModel _step(Headless app, String commandId, String inputName) {
  final command = app.workspace.commands.find(commandId)!;
  return CommandSessionModel(
    commandId: commandId,
    current: command.inputs.firstWhere((input) => input.name == inputName),
  );
}

void main() {
  test('interactive points declarations use the point run', () {
    final app = Headless(document: false);
    for (final (commandId, input) in [
      ('draw.line', 'vertices'),
      ('draw.polyline', 'points'),
      ('draw.spline', 'points'),
      ('draw.leader', 'points'),
      ('edit.copy', 'destinations'),
      ('edit.insert', 'points'),
      ('draw.dimContinue', 'points'),
      ('draw.dimBaseline', 'points'),
    ]) {
      expect(
        usesPointRun(_step(app, commandId, input)),
        isTrue,
        reason: '$commandId.$input',
      );
    }
  });

  test('single picks are not point runs', () {
    final app = Headless(document: false);
    for (final (commandId, input) in [
      ('draw.circle', 'radius'),
      ('draw.line', 'start'),
      ('edit.trim', 'edges'),
    ]) {
      expect(
        usesPointRun(_step(app, commandId, input)),
        isFalse,
        reason: '$commandId.$input',
      );
    }
    expect(usesPointRun(const CommandSessionModel()), isFalse);
  });
}
