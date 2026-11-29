import 'dart:typed_data';

import 'package:fancad_core/src/io/dwg/legacy/r11_header.dart';
import 'package:fancad_core/src/io/dwg/legacy/r11_tables.dart';
import 'package:test/test.dart';

Uint8List _file({
  required int tableIndex,
  required int size,
  required int address,
  required void Function(ByteData bytes, int at) write,
  int blocksStart = 0,
}) {
  final data = Uint8List(0x100);
  data.setRange(0, 6, 'AC1009'.codeUnits);
  final bytes = ByteData.sublistView(data);
  bytes.setUint16(0x0d, 3, Endian.little);
  bytes.setUint16(0x0f, 5, Endian.little);
  bytes.setUint16(0x11, 205, Endian.little);
  bytes.setUint32(0x1c, blocksStart, Endian.little);
  for (var i = 0; i < 5; i++) {
    final at = 0x2c + i * 10;
    bytes.setUint16(at, 0, Endian.little);
    bytes.setInt16(at + 2, 0, Endian.little);
  }
  final at = 0x2c + tableIndex * 10;
  bytes.setUint16(at, size, Endian.little);
  bytes.setInt16(at + 2, 1, Endian.little);
  bytes.setUint32(at + 6, address, Endian.little);
  write(bytes, address);
  return data;
}

void _fixedName(ByteData bytes, int at, String name) {
  for (var i = 0; i < 32; i++) {
    bytes.setUint8(at + i, i < name.length ? name.codeUnitAt(i) : 0);
  }
}

void main() {
  test('a LAYER record reads its name, colour and linetype index', () {
    final data = _file(
      tableIndex: 1,
      size: 41,
      address: 0x60,
      write: (bytes, at) {
        bytes.setUint8(at, 0); // flag
        _fixedName(bytes, at + 1, 'WALLS');
        bytes.setInt16(at + 33, -1, Endian.little); // used
        bytes.setUint16(at + 35, 7, Endian.little); // CMC
        bytes.setUint16(at + 37, 0, Endian.little); // ltype index
      },
    );
    final header = R11Header.parse(data);
    final layer = R11Tables.parse(data, header).byTable('LAYER').single;
    expect(layer.name, 'WALLS');
    expect(layer.flag, 0);
    expect(layer.values['used'], -1);
    expect(layer.values['color'], 7);
    expect(layer.values['ltype_index'], 0);
  });

  test('a BLOCK offset is made absolute against blocks_start', () {
    final data = _file(
      tableIndex: 0,
      size: 45,
      address: 0x60,
      blocksStart: 0x1000,
      write: (bytes, at) {
        bytes.setUint8(at, 0x40);
        _fixedName(bytes, at + 1, 'BLOCK1');
        bytes.setInt16(at + 33, -1, Endian.little);
        bytes.setUint32(at + 35, 0x40000066, Endian.little);
        bytes.setInt16(at + 39, -1, Endian.little);
        bytes.setInt16(at + 41, -1, Endian.little);
      },
    );
    final header = R11Header.parse(data);
    final block = R11Tables.parse(data, header).byTable('BLOCK').single;
    expect(block.name, 'BLOCK1');
    expect(block.values['block_offset'], 0x66);
    expect(block.values['block_address'], 0x1066);
  });

  test('decodes table names with the drawing codepage', () {
    final data = _file(
      tableIndex: 1,
      size: 41,
      address: 0x60,
      write: (bytes, at) {
        bytes.setUint8(at, 0);
        bytes.setUint8(at + 1, 0xd6); // 中 in GBK
        bytes.setUint8(at + 2, 0xd0);
        bytes.setInt16(at + 33, -1, Endian.little);
        bytes.setUint16(at + 35, 7, Endian.little);
        bytes.setUint16(at + 37, 0, Endian.little);
      },
    );
    final header = R11Header.parse(data);
    expect(
      R11Tables.parse(data, header, codepage: 39).byTable('LAYER').single.name,
      '中',
    );
  });
}
