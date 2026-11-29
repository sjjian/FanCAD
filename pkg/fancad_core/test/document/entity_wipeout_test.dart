import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  test('a WIPEOUT keeps its clip polygon through JSON', () {
    final entity = WipeoutEntity(
      id: 7,
      origin: const Vec2(1, 2),
      uVector: const Vec2(2, 0),
      vVector: const Vec2(0, 3),
      clipVertices: Float64List.fromList([0, 0, 1, 0, 1, 1, 0, 1]),
    );

    final restored = CadEntity.fromJson(entity.toJson());

    expect(restored, isA<WipeoutEntity>());
    final wipeout = restored as WipeoutEntity;
    expect(wipeout.origin, entity.origin);
    expect(wipeout.uVector, entity.uVector);
    expect(wipeout.vVector, entity.vVector);
    expect(wipeout.clipVertices, entity.clipVertices);
    expect(wipeout.vertexCount, 4);
  });
}
