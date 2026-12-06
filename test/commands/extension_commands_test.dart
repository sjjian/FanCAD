import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'dart:io';

import 'package:fancad/fancad.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_extension/fancad_extension.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/workspace.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Headless app;
  late Directory root;
  late ExtensionCommands scripts;

  setUp(() {
    root = tempDir(prefix: 'fancad-scripts');
    app = Headless();
    scripts = ExtensionCommands(
      directory: root.path,
      runSource: (source, {required args, required label}) async {
        if (source.contains('throw')) {
          return const CommandResult.failed('boom');
        }
        return CommandResult.ok(data: {'value': source.trim(), 'args': args});
      },
    );
    for (final descriptor in scripts.descriptors()) {
      app.workspace.commands.register(descriptor);
    }
    scripts.watch(app.workspace.commands);
    addTearDown(scripts.release);
  });

  void approveAll() {
    final subscription = app.workspace.approvals.listen(
      (request) => request.approve(),
    );
    addTearDown(subscription.cancel);
  }

  Future<void> eventually(bool Function() check) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!check()) {
      if (DateTime.now().isAfter(deadline)) fail('timed out');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<CommandResult> run(
    String id, [
    Map<String, Object?> args = const {},
  ]) => app.workspace.runHeadless(id, args: args);

  Future<CommandResult> invoke(
    String id, [
    Map<String, Object?> args = const {},
  ]) => app.workspace.runExtension(id, args: args);

  test('extensions.doc returns the writing guide', () async {
    final result = await run('extensions.doc');
    expect(result.status, CommandStatus.ok);
    expect(result.data!['guide'], extensionGuide);
    expect(result.data!['guide'], contains('fancad.commands.execute'));
    expect(result.data!['guide'], contains('param center: point'));
  });

  test(
    'write, list, read, run, and delete stay inside the scripts folder',
    () async {
      approveAll();
      expect((await run('extensions.list')).data!['extensions'], isEmpty);

      final wrote = await run('extensions.write', {
        'name': 'polar',
        'content': '1 + 1\n',
      });
      expect(wrote.status, CommandStatus.ok);
      expect(File(p.join(root.path, 'polar.js')).readAsStringSync(), '1 + 1\n');

      final escaped = await run('extensions.write', {
        'name': '../secret',
        'content': 'nope',
      });
      expect(escaped.status, CommandStatus.failed);

      final listed = await run('extensions.list');
      expect(listed.data!['extensions'], [
        {'name': 'polar'},
      ]);

      final read = await run('extensions.read', {'name': 'polar.js'});
      expect(read.data!['content'], '1 + 1\n');
      expect(read.data!.containsKey('description'), isFalse);

      const noted = '''
/**
 * description: Arrays the selection
 *   around its center.
 * usage: Select objects, then run.
 */
1 + 1
''';
      final withNote = await run('extensions.write', {
        'name': 'noted',
        'content': noted,
      });
      expect(withNote.status, CommandStatus.ok);
      final notedList =
          (await run('extensions.list')).data!['extensions'] as List;
      expect(
        notedList.singleWhere((item) => (item as Map)['name'] == 'noted'),
        {
          'name': 'noted',
          'description': 'Arrays the selection around its center.',
          'usage': 'Select objects, then run.',
        },
      );
      final notedRead = await run('extensions.read', {'name': 'noted'});
      expect(
        notedRead.data!['description'],
        'Arrays the selection around its center.',
      );
      expect(notedRead.data!['usage'], 'Select objects, then run.');

      final blocked = await run('extension.polar');
      expect(blocked.status, CommandStatus.failed);
      expect(blocked.message, contains('runHeadless'));

      final ran = await invoke('polar');
      expect(ran.status, CommandStatus.ok);
      expect(ran.data!['value'], '1 + 1');
      expect(ran.data!['args'], isEmpty);

      final byId = await invoke('extension.polar');
      expect(byId.status, CommandStatus.ok);

      final inline = await run('extensions.run', {'source': 'throw'});
      expect(inline.status, CommandStatus.failed);
      expect(inline.message, 'boom');

      final named = await run('extensions.run', {'name': 'polar'});
      expect(named.status, CommandStatus.failed);

      await run('extensions.run', {'source': 'throw'});
      expect(
        (await run('extensions.list')).data!['extensions'],
        isNot(contains(containsPair('error', 'boom'))),
      );

      final bad = await run('extensions.write', {
        'name': 'bad',
        'content': 'throw',
      });
      expect(bad.status, CommandStatus.ok);
      final failed = await invoke('bad');
      expect(failed.message, 'boom');
      final after = (await run('extensions.list')).data!['extensions'] as List;
      expect(
        after.singleWhere((item) => (item as Map)['name'] == 'bad')['error'],
        'boom',
      );

      expect(
        (await run('extensions.delete', {'name': 'polar'})).status,
        CommandStatus.ok,
      );
      expect(File(p.join(root.path, 'polar.js')).existsSync(), isFalse);
    },
  );

  test('writing without content refuses to replace a saved script', () async {
    expect(
      (await run('extensions.write', {
        'name': 'polar',
        'content': '1 + 1\n',
      })).status,
      CommandStatus.ok,
    );

    final omitted = await run('extensions.write', {'name': 'polar'});

    expect(omitted.status, CommandStatus.failed);
    expect(omitted.message, contains('needs content'));
    expect(File(p.join(root.path, 'polar.js')).readAsStringSync(), '1 + 1\n');
  });

  test('only the opening comment supplies description and usage', () {
    expect(
      extensionNote(
        '// description: Line form.\n// usage: Just run.\n1\n',
      ).description,
      'Line form.',
    );
    expect(
      extensionNote(
        '// description: Line form.\n// usage: Just run.\n1\n',
      ).usage,
      'Just run.',
    );
    expect(
      extensionNote(
        'const x = 1;\n/**\n * description: hidden\n */\n',
      ).description,
      isNull,
    );
    expect(
      extensionNote('/**\n * description: \n * usage:\n */\n').usage,
      isNull,
    );
    final noted = extensionNote('''
/**
 * description: Circles.
 * param center: point Centre
 * param count: integer = 3 How many
 * param nope: widget
 */
''');
    expect(noted.params.map((param) => param.name), ['center', 'count']);
    expect(noted.params.first.kind.name, 'point');
    expect(noted.params.first.required, isTrue);
    expect(noted.params.last.defaultValue, 3);
    expect(noted.params.last.required, isFalse);
    expect(noted.params.last.prompt, 'How many');
    expect(noted.description, 'Circles.');
    expect(noted.problem, contains('"widget" is not a type'));
  });

  test('a quoted default keeps its spaces', () {
    final noted = extensionNote('''
/**
 * param label: text = "Hello world" What to write
 * param tag: text = 'a b'
 */
''');
    expect(noted.problem, isNull);
    expect(noted.params.first.defaultValue, 'Hello world');
    expect(noted.params.first.prompt, 'What to write');
    expect(noted.params.last.defaultValue, 'a b');
  });

  test('a param line that cannot be read is reported, not folded in', () {
    for (final line in [
      'param count: integer = many',
      'param label: text = "open',
      'param 2x: number',
      'param a: number\n * param a: number',
    ]) {
      final noted = extensionNote('/**\n * description: X\n * $line\n */\n');
      expect(noted.problem, isNotNull, reason: line);
      expect(noted.description, 'X', reason: line);
    }
  });

  test('a saved extension with a bad param line refuses to run', () async {
    File(
      p.join(root.path, 'bad.js'),
    ).writeAsStringSync('/**\n * param n: widget\n */\nreturn 1;\n');
    scripts.changed();
    expect(scripts.list().single.error, contains('"widget" is not a type'));
    final result = await invoke('extension.bad');
    expect(result.status, CommandStatus.failed);
    expect(result.message, contains('bad:'));
  });

  test('a saved script command asks only for missing parameters', () async {
    const source = '''
/**
 * description: Concentric circles.
 * param center: point Centre
 * param count: integer = 3 Count
 */
1
''';
    expect(
      (await run('extensions.write', {
        'name': 'rings',
        'content': source,
      })).status,
      CommandStatus.ok,
    );
    final listed = (await run('extensions.list')).data!['extensions'] as List;
    final rings =
        listed.singleWhere((item) => (item as Map)['name'] == 'rings') as Map;
    expect(rings['params'], [
      {'name': 'center', 'type': 'point', 'prompt': 'Centre', 'required': true},
      {
        'name': 'count',
        'type': 'integer',
        'prompt': 'Count',
        'required': false,
        'default': {'kind': 'number', 'value': 3},
      },
    ]);

    final missing = await invoke('rings');
    expect(missing.status, CommandStatus.failed);
    expect(missing.message, contains('center'));

    final ran = await invoke('rings', {
      'center': [1, 2],
    });
    expect(ran.status, CommandStatus.ok);
    expect(ran.data!['args'], {
      'center': {'kind': 'point', 'x': 1.0, 'y': 2.0},
      'count': {'kind': 'number', 'value': 3},
    });
  });

  test('an angle reaches the script in degrees however it arrives', () async {
    await run('extensions.write', {
      'name': 'turn',
      'content': '/**\n * param by: angle = 90 Angle\n */\n1\n',
    });
    Future<Object?> angleOf(Future<CommandResult> running) async =>
        (((await running).data!['args'] as Map)['by'] as Map)['value'];

    expect(await angleOf(invoke('turn', {'by': 30})), closeTo(30, 1e-9));
    expect(await angleOf(invoke('turn')), closeTo(90, 1e-9));
    expect(
      await angleOf(app.workspace.run('extension.turn', args: {'by': 45})),
      closeTo(45, 1e-9),
    );
    expect(
      await angleOf(app.workspace.run('extension.turn')),
      closeTo(90, 1e-9),
    );
  });

  test('a disabled script leaves the command line and can come back', () async {
    expect(
      (await run('extensions.write', {
        'name': 'rings',
        'content': '1\n',
      })).status,
      CommandStatus.ok,
    );
    expect(app.workspace.commands.find('rings'), isNotNull);

    scripts.setEnabled('rings', false);
    expect(app.workspace.commands.find('rings'), isNull);
    expect(app.workspace.commands.find('extension.rings'), isNull);
    final listed = (await run('extensions.list')).data!['extensions'] as List;
    final rings =
        listed.singleWhere((item) => (item as Map)['name'] == 'rings') as Map;
    expect(rings['enabled'], isFalse);

    scripts.setEnabled('rings', true);
    expect(app.workspace.commands.find('extension.rings'), isNotNull);
    expect(scripts.disabled, isEmpty);
  });

  test(
    'a file saved or deleted outside the app updates the commands',
    () async {
      final file = File(p.join(root.path, 'outside.js'))
        ..writeAsStringSync('1\n');
      await eventually(
        () => app.workspace.commands.find('extension.outside') != null,
      );
      file.deleteSync();
      await eventually(
        () => app.workspace.commands.find('extension.outside') == null,
      );
      expect(scripts.list(), isEmpty);
    },
  );

  test('a tool name is never an extension alias', () {
    File(p.join(root.path, 'exec.js')).writeAsStringSync('1\n');
    scripts.changed();
    expect(app.workspace.commands.find('extension.exec')!.aliases, isEmpty);
  });

  test('a clashing id is reported and the rest still register', () {
    app.workspace.commands.register(
      CommandDescriptor(
      spec: CommandSpec(
        id: 'extension.taken',
        title: 'Taken',
        inputs: const [],
      ),
      handler: (_) async => const CommandResult.ok(),
    ),
    );
    File(p.join(root.path, 'taken.js')).writeAsStringSync('1\n');
    File(p.join(root.path, 'free.js')).writeAsStringSync('1\n');
    scripts.changed();
    expect(app.workspace.commands.find('extension.free'), isNotNull);
    final taken = scripts.list().singleWhere((entry) => entry.name == 'taken');
    expect(taken.error, contains('already registered'));
  });

  test('exec is not a command', () async {
    expect(app.workspace.commands.find('exec'), isNull);
    final result = await run('exec', {'source': '1 + 1'});
    expect(result.status, CommandStatus.failed);
    expect(result.message, contains('Unknown command'));
  });
}
