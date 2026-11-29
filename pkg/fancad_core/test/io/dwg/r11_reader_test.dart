import 'dart:typed_data';

import 'package:fancad_core/src/io/dwg/dwg_reader.dart';
import 'package:fancad_core/src/io/dwg/legacy/r11_reader.dart';
import 'package:test/test.dart';

/// A minimal AC1009 file: one LAYER record and one LINE entity.
Uint8List _file() {
  final data = Uint8List(0x100);
  data.setRange(0, 6, 'AC1009'.codeUnits);
  final bytes = ByteData.sublistView(data);
  data[0x0b] = 0;
  data[0x0c] = 1;
  bytes.setUint16(0x0d, 3, Endian.little);
  bytes.setUint16(0x0f, 5, Endian.little);
  bytes.setUint16(0x11, 205, Endian.little);
  bytes.setUint32(0x14, 0x80, Endian.little); // entities_start
  bytes.setUint32(0x18, 0x80 + 58, Endian.little); // entities_end
  bytes.setUint32(0x1c, 0, Endian.little); // blocks_start
  bytes.setUint32(0x20, 0, Endian.little); // blocks_size
  bytes.setUint32(0x24, 0, Endian.little); // extras_start
  bytes.setUint32(0x28, 0, Endian.little); // extras_size

  // LAYER table at 0x40: flag RC, name 32, used RS, colour RS, ltype RS, CRC.
  bytes.setUint16(0x2c + 10, 41, Endian.little);
  bytes.setInt16(0x2c + 12, 1, Endian.little);
  bytes.setUint32(0x2c + 16, 0x40, Endian.little);
  data[0x40] = 0; // flag
  data[0x41] = '0'.codeUnitAt(0);
  bytes.setInt16(0x40 + 33, -1, Endian.little);
  bytes.setUint16(0x40 + 35, 7, Endian.little); // colour 7
  bytes.setUint16(0x40 + 37, 0, Endian.little); // ltype index

  // LINE at 0x80: type RC, flag RC, size RS, layer RS, opts RS, 3RD start,
  // 3RD end, CRC.
  data[0x80] = 1; // LINE
  data[0x81] = 0; // no optional common data
  bytes.setUint16(0x82, 58, Endian.little);
  bytes.setUint16(0x84, 0, Endian.little); // layer 0
  bytes.setUint16(0x86, 0, Endian.little); // opts
  const doubles = [2.0, 3.0, 4.0, 3.0, 4.0, 5.0];
  for (var i = 0; i < doubles.length; i++) {
    data.buffer.asByteData().setFloat64(
      0x88 + i * 8,
      doubles[i],
      Endian.little,
    );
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
}
