import 'dart:io';

import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:test/test.dart';

void main() {
  group('convention', () {
    test('depends on nothing but the engine', () {
      // The whole point of this package: it is a convention, so it may not
      // reach into the command runtime, the application or Flutter.
      // `dart test` keeps the caller's directory, so look for the package
      // first and fall back to the current directory.
      final local = Directory('pkg/fancad_command_v2/lib');
      final root = local.existsSync() ? local : Directory('lib');
      final allowed = RegExp(
        r'^(dart:|package:fancad_core/|package:meta/|[a-z_]+\.dart$)',
      );
      final offenders = <String>[];
      for (final file
          in root
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))) {
        for (final line in file.readAsLinesSync()) {
          final trimmed = line.trim();
          if (!trimmed.startsWith('import ')) continue;
          final target = trimmed
              .replaceFirst('import ', '')
              .replaceFirst(';', '')
              .replaceAll("'", '')
              .replaceAll(RegExp(r'\s+as\s+\w+$'), '')
              .trim();
          if (!allowed.hasMatch(target)) {
            offenders.add('${file.path}: $target');
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('a command declares only its identity and its inputs', () {
      const spec = CommandSpec(
        id: 'draw.circle',
        title: 'Circle',
        category: 'Draw',
        aliases: ['c', 'circle'],
        inputs: [
          InputDecl(kind: InputKind.point, name: 'center'),
          InputDecl(kind: InputKind.distance, name: 'radius', from: 'center'),
        ],
      );
      expect(spec.inputs.map((input) => input.name), ['center', 'radius']);
      expect(spec.inputs.last.from, 'center');
      expect(spec.inputs.last.required, isTrue);
    });
  });

  group('CommandRun', () {
    test('is the whole state: what was collected, in order', () {
      const spec = CommandSpec(
        id: 'draw.circle',
        title: 'Circle',
        inputs: [
          InputDecl(kind: InputKind.point, name: 'center'),
          InputDecl(kind: InputKind.distance, name: 'radius'),
        ],
      );
      const empty = CommandRun(spec);
      expect(empty.values, isEmpty);
      expect(empty.has('center'), isFalse);
      expect(empty.value<double>('radius'), isNull);

      final half = CommandRun(spec, const {'center': 'a point'});
      expect(half.values.length, 1);
      expect(half.has('center'), isTrue);
      expect(half.has('radius'), isFalse);

      final full = CommandRun(spec, const {
        'center': 'a point',
        'radius': 10.0,
      });
      expect(full.value<double>('radius'), 10.0);
      expect(full.toString(), 'CommandRun(draw.circle: 2/2)');
    });
  });
}
