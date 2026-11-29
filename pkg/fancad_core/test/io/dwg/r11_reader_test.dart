import 'dart:typed_data';

import 'package:fancad_core/src/io/dwg/dwg_reader.dart';
import 'package:fancad_core/src/io/dwg/legacy/r11_reader.dart';
import 'package:test/test.dart';

const _magic = {
  2: 'AC1003',
  3: 'AC2.10',
  9: 'AC1004',
  10: 'AC1006',
  11: 'AC1009',
};

/// A minimal pre-R13 file: one LAYER record and one LINE entity.
///
/// R11/R12 add a `used` field and a two-byte CRC to every table and entity
/// record; R10 has neither. R10 stores a 3D LINE, R9 only a 2D one.
Uint8List _file({int version = 11}) {
  final data = Uint8List(0x100);
  final hasCrc = version >= 11;
  final lineSize = version >= 11 ? 58 : (version >= 10 ? 56 : 40);
  data.setRange(0, 6, _magic[version]!.codeUnits);
  final bytes = ByteData.sublistView(data);
  data[0x0b] = 0;
  data[0x0c] = 1;
  bytes.setUint16(0x0d, 3, Endian.little);
  bytes.setUint16(0x0f, 5, Endian.little);
  bytes.setUint16(0x11, switch (version) {
    2 => 122,
    3 => 83,
    9 => 129,
    10 => 158,
    _ => 205,
  }, Endian.little);
  bytes.setUint32(0x14, 0x80, Endian.little); // entities_start
  bytes.setUint32(0x18, 0x80 + lineSize, Endian.little); // entities_end
  bytes.setUint32(0x1c, 0, Endian.little); // blocks_start
  bytes.setUint32(0x20, 0, Endian.little); // blocks_size
  bytes.setUint32(0x24, 0, Endian.little); // extras_start
  bytes.setUint32(0x28, 0, Endian.little); // extras_size

  // LAYER table at 0x40: flag RC, name 32, [used RS], colour RS, ltype RS,
  // [CRC].
  bytes.setUint16(0x2c + 10, hasCrc ? 41 : 37, Endian.little);
  bytes.setInt16(0x2c + 12, 1, Endian.little);
  bytes.setUint32(0x2c + 16, 0x40, Endian.little);
  data[0x40] = 0; // flag
  data[0x41] = '0'.codeUnitAt(0);
  final field = 0x40 + (hasCrc ? 35 : 33);
  if (hasCrc) bytes.setInt16(0x40 + 33, -1, Endian.little); // used
  bytes.setUint16(field, 7, Endian.little); // colour 7
  bytes.setUint16(field + 2, 0, Endian.little); // ltype index

  // LINE at 0x80: type RC, flag RC, size RS, layer RS, opts RS, endpoints,
  // [CRC].
  data[0x80] = 1; // LINE
  data[0x81] = 0; // no optional common data
  bytes.setUint16(0x82, lineSize, Endian.little);
  bytes.setUint16(0x84, 0, Endian.little); // layer 0
  bytes.setUint16(0x86, 0, Endian.little); // opts
  final doubles = version >= 10
      ? const [2.0, 3.0, 4.0, 3.0, 4.0, 5.0]
      : const [2.0, 3.0, 3.0, 4.0];
  for (var i = 0; i < doubles.length; i++) {
    data.buffer.asByteData().setFloat64(
      0x88 + i * 8,
      doubles[i],
      Endian.little,
    );
  }
  return data;
}

/// A minimal AC1.40 file: the header-variable prefix ends at 0x202 and is
/// followed by one RS-typed LINE.
Uint8List _r14File() {
  final data = Uint8List(0x300);
  data.setRange(0, 6, 'AC1.40'.codeUnits);
  final bytes = ByteData.sublistView(data);
  const entityStart = 0x202;
  const lineSize = 2 + 2 + 16 + 16;
  bytes.setUint32(0x24, entityStart + lineSize, Endian.little); // dwg_size
  bytes.setUint16(0x28, 1, Endian.little); // numentities
  bytes.setUint16(entityStart, 1, Endian.little); // LINE
  bytes.setUint16(entityStart + 2, 1, Endian.little); // layer 1
  const doubles = [2.0, 3.0, 3.0, 4.0];
  for (var i = 0; i < doubles.length; i++) {
    bytes.setFloat64(entityStart + 4 + i * 8, doubles[i], Endian.little);
  }
  return data;
}

void main() {
  test('the R11 reader decodes a LINE and maps its layer index', () {
    final drawing = R11Reader.read(_file());
    expect(drawing.version, 11);
    expect(drawing.entities, hasLength(1));
    final line = drawing.entities.single;
    expect(line.typeName, 'LINE');
    expect(line.type, 0x13);
    expect(line.values, [2.0, 3.0, 4.0, 3.0, 4.0, 5.0]);
    expect(line.colorIndex, 256); // ByLayer
    expect(line.entmode, 2); // model space
    expect(drawing.layerOf(line)?.name, '0');
    expect(drawing.layers.values.single.colorIndex, 7);
  });

  test('DwgReader dispatches AC1009 to the legacy decoder', () {
    final data = _file();
    expect(DwgReader.supportsBytes(data), isTrue);
    final drawing = DwgReader.readBytes(data);
    expect(drawing.version, 11);
    expect(drawing.entities.single.typeName, 'LINE');
  });

  test('R10 omits the used field and CRCs but keeps the same framing', () {
    final data = _file(version: 10);
    expect(DwgReader.supportsBytes(data), isTrue);
    final drawing = DwgReader.readBytes(data);
    expect(drawing.version, 10);
    final line = drawing.entities.single;
    expect(line.typeName, 'LINE');
    expect(line.values, [2.0, 3.0, 4.0, 3.0, 4.0, 5.0]);
    expect(drawing.layers.values.single.colorIndex, 7);
    expect(drawing.layerOf(line)?.name, '0');
  });

  test('AC1.40 reads the RS-typed entity stream without record sizes', () {
    final data = _r14File();
    expect(DwgReader.supportsBytes(data), isTrue);
    final drawing = DwgReader.readBytes(data);
    expect(drawing.version, 1);
    final line = drawing.entities.single;
    expect(line.typeName, 'LINE');
    expect(line.values, [2.0, 3.0, 0, 3.0, 4.0, 0]);
    expect(drawing.layerOf(line)?.name, '0');
  });

  for (final version in [9, 3, 2]) {
    test('${_magic[version]} keeps a LINE 2D and is dispatched', () {
      final data = _file(version: version);
      expect(DwgReader.supportsBytes(data), isTrue);
      final drawing = DwgReader.readBytes(data);
      expect(drawing.version, version);
      final line = drawing.entities.single;
      expect(line.typeName, 'LINE');
      expect(line.values, [2.0, 3.0, 0, 3.0, 4.0, 0]);
      expect(drawing.layerOf(line)?.name, '0');
    });
  }
}
