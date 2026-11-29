import 'dart:typed_data';

import 'package:fancad_core/src/io/dwg/dwg_reader.dart';
import 'package:fancad_core/src/io/dwg/writer/bit_writer.dart';
import 'package:test/test.dart';

/// One object-map page: size, entries, and a CRC that the decoder skips.
Uint8List _page(List<(int, int)> entries) {
  final writer = DwgBitWriter();
  for (final (handle, offset) in entries) {
    writer
      ..umc(handle)
      ..mc(offset);
  }
  final data = writer.finish();
  // The page size counts the two-byte header and the entries, but not the CRC.
  final size = 2 + data.length;
  return Uint8List.fromList([size >> 8, size & 0xff, ...data, 0, 0]);
}

void main() {
  group('object map offsets', () {
    test('reads pages in order and accumulates the offset delta', () {
      final stream = Uint8List.fromList([
        ..._page([(1, 4), (1, 4)]),
        ..._page([(1, 10)]),
        0,
        2,
        0,
        0,
      ]);

      expect(DwgReader.decodeObjectMapOffsets(stream), [4, 8, 10]);
    });

    test('stops at the terminator page instead of reading a stale tail', () {
      // Some writers leave bytes after the two-byte terminator page. Reading
      // them as a page header would run past the section and fail the open.
      final stream = Uint8List.fromList([
        ..._page([(1, 4)]),
        0,
        2,
        0,
        0,
        2,
        0xc0,
        0,
        0,
        0,
        0,
      ]);

      expect(DwgReader.decodeObjectMapOffsets(stream), [4]);
    });

    test('a page that runs past the section without a terminator fails', () {
      final stream = Uint8List.fromList([2, 0xc0, 0, 0]);

      expect(
        () => DwgReader.decodeObjectMapOffsets(stream),
        throwsFormatException,
      );
    });
  });
}
