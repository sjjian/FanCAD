import 'dart:convert';
import 'dart:io';

import 'package:fancad_command/fancad_command.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/workspace.dart';

void main() {
  test('the registered built-ins still match the command manifest', () {
    final app = Headless(document: false);
    final current = [
      for (final command in app.workspace.commands.all) _entryOf(command),
    ]..sort((a, b) => (a['id']! as String).compareTo(b['id']! as String));
    final fixture =
        jsonDecode(
              File('test/fixtures/command_manifest.json').readAsStringSync(),
            )
            as Map<String, Object?>;
    final expected = [
      for (final command in (fixture['commands']! as List))
        _normalize(Map<String, Object?>.from(command as Map)),
    ]..sort((a, b) => (a['id']! as String).compareTo(b['id']! as String));

    expect(current, expected);
  });
}

Map<String, Object?> _entryOf(CommandDefinition command) => {
  'id': command.id,
  'category': command.category,
  'aliases': [...command.aliases]..sort(),
  'inputs': [
    for (final input in command.inputs)
      {
        'kind': input.kind.name,
        'name': input.name,
        if (input.from != null) 'from': input.from,
        'required': input.required,
        if (input.interactive) 'interactive': true,
        if (input.allowsEmpty) 'allowsEmpty': true,
        if (input.options.isNotEmpty) 'options': input.options,
      },
  ],
};

Map<String, Object?> _normalize(Map<String, Object?> command) {
  final aliases = [...(command['aliases'] as List? ?? const [])]..sort();
  return {
    'id': command['id'],
    'category': command['category'],
    'aliases': aliases,
    'inputs': [
      for (final input in (command['inputs'] as List? ?? const []))
        {
          'kind': (input as Map)['kind'],
          'name': input['name'],
          if (input['from'] != null) 'from': input['from'],
          'required': input['required'],
          if (input['interactive'] == true) 'interactive': true,
          if (input['allowsEmpty'] == true) 'allowsEmpty': true,
          if (input['options'] != null) 'options': input['options'],
        },
    ],
  };
}
