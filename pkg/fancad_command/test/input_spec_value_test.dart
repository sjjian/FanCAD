import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:test/test.dart';

void main() {
  group('InputSpec values', () {
    test('every spec names its wire type', () {
      expect(const TextInputSpec().wireName, 'text');
      expect(const KeywordInputSpec(options: ['a']).wireName, 'choice');
      expect(const NumberInputSpec().wireName, 'number');
      expect(const IntegerInputSpec().wireName, 'integer');
      expect(const ConfirmInputSpec().wireName, 'boolean');
      expect(const PointInputSpec().wireName, 'point');
      expect(const DistanceInputSpec().wireName, 'distance');
      expect(const AngleInputSpec().wireName, 'angle');
      expect(const EntityInputSpec().wireName, 'entity');
      expect(const SelectionInputSpec().wireName, 'selection');
      expect(const JsonInputSpec().wireName, 'json');
      expect(const PointRunInputSpec().wireName, 'points');
      expect(const WindowInputSpec().wireName, 'window');
    });

    test('every spec declares how the command line should ask', () {
      expect(const TextInputSpec().kind, CommandPromptKind.text);
      expect(
        const KeywordInputSpec(options: ['a']).kind,
        CommandPromptKind.choice,
      );
      expect(const NumberInputSpec().kind, CommandPromptKind.number);
      expect(const IntegerInputSpec().kind, CommandPromptKind.number);
      expect(const ConfirmInputSpec().kind, CommandPromptKind.choice);
      expect(const PointInputSpec().kind, CommandPromptKind.point);
      expect(const DistanceInputSpec().kind, CommandPromptKind.measure);
      expect(const AngleInputSpec().kind, CommandPromptKind.measure);
      expect(const EntityInputSpec().kind, CommandPromptKind.selection);
      expect(const SelectionInputSpec().kind, CommandPromptKind.selection);
      expect(const PointRunInputSpec().kind, CommandPromptKind.point);
      expect(const WindowInputSpec().kind, CommandPromptKind.point);
    });

    test('parseText builds the shared value', () {
      expect(
        const PointInputSpec().parseText('1,2'),
        const InputValue.point(1, 2),
      );
      expect(
        const AngleInputSpec().parseText('30'),
        const InputValue.number(30),
      );
      expect(
        const IntegerInputSpec().parseText('3'),
        const InputValue.number(3),
      );
      expect(
        const ConfirmInputSpec().parseText('yes'),
        const InputValue.boolean(true),
      );
      expect(
        const SelectionInputSpec().parseText('1,2'),
        const InputValue.selection([1, 2]),
      );
      expect(
        const TextInputSpec().parseText('WALLS'),
        const InputValue.text('WALLS'),
      );
      expect(const PointInputSpec().parseText('nope'), isNull);
    });

    test('unwrap applies units and shape checks', () {
      expect(
        const PointInputSpec().unwrap(const InputValue.point(3, 4)).value,
        const Vec2(3, 4),
      );
      expect(
        const AngleInputSpec().unwrap(const InputValue.number(90)).value,
        90,
      );
      expect(
        const IntegerInputSpec().unwrap(const InputValue.number(3)).value,
        3,
      );
      expect(
        const IntegerInputSpec().unwrap(const InputValue.number(3.5)).canAccept,
        isFalse,
      );
      expect(
        const NumberInputSpec(
          min: 1,
        ).unwrap(const InputValue.number(0)).canAccept,
        isFalse,
      );
      expect(
        const SelectionInputSpec(
          mode: SelectionMode.single,
        ).unwrap(const InputValue.selection([1, 2])).canAccept,
        isFalse,
      );
      expect(
        const KeywordInputSpec(
          options: ['center', 'end'],
        ).unwrap(const InputValue.text('cen')).value,
        'center',
      );
      expect(
        const KeywordInputSpec(
          options: ['center', 'end'],
        ).unwrap(const InputValue.text('nope')).canAccept,
        isFalse,
      );
      expect(
        const EntityInputSpec()
            .unwrap(const InputValue.selection([1]))
            .canAccept,
        isFalse,
      );
    });

    test('accepts describes which declared params can answer a prompt', () {
      expect(
        const DistanceInputSpec().accepts(const NumberInputSpec()),
        isTrue,
      );
      expect(
        const SelectionInputSpec().accepts(const EntityInputSpec()),
        isTrue,
      );
      expect(
        const TextInputSpec().accepts(const KeywordInputSpec(options: [])),
        isTrue,
      );
      expect(const PointInputSpec().accepts(const TextInputSpec()), isFalse);
      expect(const PointInputSpec().accepts(const PointInputSpec()), isTrue);
    });
  });
}
