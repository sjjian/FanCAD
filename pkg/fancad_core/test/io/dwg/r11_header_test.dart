import 'dart:typed_data';

import 'package:fancad_core/src/io/dwg/legacy/r11_header.dart';
import 'package:test/test.dart';

Uint8List _header() {
  final data = Uint8List(0x60);
  data.setRange(0, 6, 'AC1009'.codeUnits);
  final bytes = ByteData.sublistView(data);
  data[0x0b] = 0; // maint
  data[0x0c] = 1; // zero_one_or_three
  bytes.setUint16(0x0d, 3, Endian.little); // numentity_sections
  bytes.setUint16(0x0f, 5, Endian.little); // sections
  bytes.setUint16(0x11, 205, Endian.little); // numheader_vars
  data[0x13] = 0; // dwg_version
  bytes.setUint32(0x14, 0x6cf, Endian.little); // entities_start
  bytes.setUint32(0x18, 0xb2c, Endian.little); // entities_end
  bytes.setUint32(0x1c, 0x11cf, Endian.little); // blocks_start
  bytes.setUint32(0x20, 0x4000027f, Endian.little); // blocks_size
  bytes.setUint32(0x24, 0x146e, Endian.little); // extras_start
  bytes.setUint32(0x28, 0x80000000, Endian.little); // extras_size
  final tables = [
    (0x2d, 3, 0x0b4c), // BLOCK
    (0x29, 2, 0x0bf3), // LAYER
    (0xc6, 2, 0x0c65), // STYLE
    (0xbf, 1, 0x0e11), // LTYPE
    (0x99, 0, 0x0ef0), // VIEW
  ];
  for (var i = 0; i < tables.length; i++) {
    final at = 0x2c + i * 10;
    final (size, number, address) = tables[i];
    bytes.setUint16(at, size, Endian.little);
    bytes.setInt16(at + 2, number, Endian.little);
    bytes.setUint16(at + 4, 0, Endian.little);
    bytes.setUint32(at + 6, address, Endian.little);
  }
  return data;
}

void main() {
  test('an R11/R12 header reads the fixed fields and table pointers', () {
    final header = R11Header.parse(_header());
    expect(header.magic, 'AC1009');
    expect(header.maintRelease, 0);
    expect(header.zeroOneOrThree, 1);
    expect(header.numEntitySections, 3);
    expect(header.sections, 5);
    expect(header.numHeaderVars, 205);
    expect(header.entitiesStart, 0x6cf);
    expect(header.entitiesEnd, 0xb2c);
    expect(header.blocksStart, 0x11cf);
    expect(header.blocksSize, 0x27f);
    expect(header.extrasStart, 0x146e);
    expect(header.extrasSize, 0);
    expect(header.tables.map((table) => table.name), [
      'BLOCK',
      'LAYER',
      'STYLE',
      'LTYPE',
      'VIEW',
    ]);
    expect(header.tables.first.address, 0x0b4c);
    expect(header.tables[1].number, 2);
    expect(header.headerVariablesStart, 0x2c + 5 * 10);
  });

  test('a newer DWG magic is not an R11/R12 header', () {
    final data = Uint8List(0x60);
    data.setRange(0, 6, 'AC1015'.codeUnits);
    expect(R11Header.supports(data), isFalse);
    expect(() => R11Header.parse(data), throwsFormatException);
  });
}
