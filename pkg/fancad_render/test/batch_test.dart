import 'dart:typed_data';
import 'dart:ui';

import 'package:fancad_render/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a line batch vertex buffer grows, exposes a filled view and can clear',
    () {
      final buffer = LineBatch(const BatchKey(Color(0xFF000000), 1)).vertices;
      expect(buffer.isEmpty, isTrue);
      buffer.add2(1, 2);
      buffer.add4(3, 4, 5, 6);
      expect(buffer.length, 6);
      expect(buffer.view, Float32List.fromList([1, 2, 3, 4, 5, 6]));
      buffer.clear();
      expect(buffer.isEmpty, isTrue);
      expect(buffer.length, 0);
    },
  );

  test(
    'BatchKey toString keeps colour and width so a merge miss can be seen',
    () {
      const key = BatchKey(Color(0xFFFFFFFF), 1.5);
      expect(key.toString(), 'BatchKey(#ffffffff, 1.5)');
      expect(key, isNot(const BatchKey(Color(0xFFFFFFFF), 2)));
    },
  );

  test(
    'a point batch counts markers and stays empty until a vertex is added',
    () {
      final batch = PointBatch(const BatchKey(Color(0xFFFF0000), 3));
      expect(batch.isEmpty, isTrue);
      expect(batch.pointCount, 0);

      batch.vertices.add2(1, 2);
      batch.vertices.add2(3, 4);
      expect(batch.pointCount, 2);
      expect(batch.isEmpty, isFalse);
      expect(batch.vertices.view, Float32List.fromList([1, 2, 3, 4]));
    },
  );

  test('overlapping segments are drawn once, either way round', () {
    final batch = LineBatch(const BatchKey(Color(0xFF00FF00), 0))
      ..vertices.add4(0, 0, 10, 0)
      ..vertices.add4(10, 0, 0, 0)
      ..vertices.add4(0.01, 0, 10, 0)
      ..vertices.add4(0, 1, 10, 1);
    batch.removeOverlaps();
    expect(batch.segmentCount, 2);
    expect(
      batch.vertices.view,
      Float32List.fromList([0, 0, 10, 0, 0, 1, 10, 1]),
    );
  });

  test('sub-pixel segments keep one per pixel', () {
    final batch = LineBatch(const BatchKey(Color(0xFF00FF00), 0))
      ..vertices.add4(3.1, 3.1, 3.3, 3.2)
      ..vertices.add4(3.6, 3.7, 3.8, 3.9)
      ..vertices.add4(4.2, 3.1, 4.4, 3.2)
      ..vertices.add4(3.0, 3.0, 9.0, 3.0);
    batch.removeOverlaps();
    expect(batch.segmentCount, 3);
  });
}
