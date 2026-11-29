import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:fancad_core/src/io/dwg/dwg_document.dart';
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
  const headerDoubles = {
    42: 1.0, // EXTMIN.x
    50: 2.0, // EXTMIN.y
    66: 4.0, // EXTMAX.x
    74: 5.0, // EXTMAX.y
    156: 1.0, // SNAPUNIT.x
    180: 0.75, // TEXTSIZE
    188: 0.2, // TRACEWID
    464: 1.3, // aspect_ratio
    482: 0.0, // AXISUNIT.x
    490: 0.25, // AXISUNIT.y
    498: 0.1, // SKETCHINC
    506: 0.5, // FILLETRAD
  };
  headerDoubles.forEach(
    (at, value) => bytes.setFloat64(at, value, Endian.little),
  );
  bytes.setUint16(196, 0, Endian.little); // CLAYER index
  bytes.setUint16(198, 7, Endian.little); // CECOLOR
  bytes.setUint16(472, 2, Endian.little); // LUNITS
  bytes.setUint16(474, 4, Endian.little); // LUPREC
  bytes.setUint16(476, 1, Endian.little); // DIMTOL
  bytes.setUint16(478, 1, Endian.little); // DIMLIM
  bytes.setUint16(entityStart, 1, Endian.little); // LINE
  bytes.setUint16(entityStart + 2, 1, Endian.little); // layer 1
  const doubles = [2.0, 3.0, 3.0, 4.0];
  for (var i = 0; i < doubles.length; i++) {
    bytes.setFloat64(entityStart + 4 + i * 8, doubles[i], Endian.little);
  }
  return data;
}

/// A minimal AC1009 file whose only entity is a SHAPE with rotation and style.
Uint8List _shapeFile() {
  final data = _file();
  final bytes = ByteData.sublistView(data);
  data[0x80] = 4; // SHAPE
  data[0x81] = 0; // no optional common data
  bytes.setUint16(0x82, 44, Endian.little);
  bytes.setUint16(0x84, 0, Endian.little); // layer index
  bytes.setUint16(0x86, 3, Endian.little); // rotation + style present
  bytes.setFloat64(0x88, 6.0, Endian.little);
  bytes.setFloat64(0x90, 7.0, Endian.little);
  bytes.setFloat64(0x98, 2.0, Endian.little);
  data[0xa0] = 131; // shape number inside the SHX file
  bytes.setFloat64(0xa1, 0.5, Endian.little); // rotation
  data[0xa9] = 0; // STYLE index
  bytes.setUint32(0x18, 0x80 + 44, Endian.little); // entities_end
  return data;
}

/// An AC1009 file with only header variables, including the tail through the
/// user variables. Entities and tables are empty.
Uint8List _tailHeaderFile({int numHeaderVars = 205}) {
  final data = Uint8List(0x800);
  final bytes = ByteData.sublistView(data);
  data.setRange(0, 6, 'AC1009'.codeUnits);
  data[0x0b] = 0;
  data[0x0c] = 1;
  bytes.setUint16(0x0d, 3, Endian.little);
  bytes.setUint16(0x0f, 5, Endian.little);
  bytes.setUint16(0x11, numHeaderVars, Endian.little);
  // The five table headers stay empty, so the drawing has no tables.
  bytes.setUint16(398, 0, Endian.little); // TEXTSTYLE index
  const dims = {
    419: 1.5, // DIMSCALE
    427: 0.25, // DIMASZ
    435: 0.125, // DIMEXO
    443: 0.5, // DIMDLI
    451: 0.375, // DIMEXE
    459: 0.0625, // DIMTP
    467: 0.125, // DIMTM
    475: 0.2, // DIMTXT
    483: 0.1, // DIMCEN
    491: 0.0, // DIMTSZ
    553: 1.5, // ELEVATION
    561: 0.25, // THICKNESS
    863: 2.5, // PDSIZE
    871: 0.75, // PLINEWID
    889: 4.5, // USERR1
    1707: 0.123, // DIMGAP
  };
  dims.forEach((at, value) => bytes.setFloat64(at, value, Endian.little));
  bytes.setUint16(1705, 16, Endian.little); // MAXACTVP
  bytes.setUint16(1723, 1, Endian.little); // VISRETAIN
  for (var i = 0; i < 3; i++) {
    bytes.setFloat64(569 + i * 8, [0.0, 0.0, 1.0][i], Endian.little);
  }
  bytes.setUint16(861, 34, Endian.little); // PDMODE
  bytes.setUint16(879, 7, Endian.little); // USERI1
  return data;
}

/// An AC1009 file with the leading header variables and one LINE at 0x200.
Uint8List _headerFile() {
  final data = Uint8List(0x240);
  data.setRange(0, 6, 'AC1009'.codeUnits);
  final bytes = ByteData.sublistView(data);
  data[0x0b] = 0;
  data[0x0c] = 1;
  bytes.setUint16(0x0d, 3, Endian.little);
  bytes.setUint16(0x0f, 5, Endian.little);
  bytes.setUint16(0x11, 205, Endian.little);
  bytes.setUint32(0x14, 0x200, Endian.little); // entities_start
  bytes.setUint32(0x18, 0x200 + 58, Endian.little); // entities_end
  // LAYER table with one record.
  bytes.setUint16(0x2c + 10, 41, Endian.little);
  bytes.setInt16(0x2c + 12, 1, Endian.little);
  bytes.setUint32(0x2c + 16, 0x1c0, Endian.little);
  data[0x1c0] = 0;
  data[0x1c1] = '0'.codeUnitAt(0);
  bytes.setInt16(0x1c0 + 33, -1, Endian.little);
  bytes.setUint16(0x1c0 + 35, 7, Endian.little);
  // Header variables.
  const extmin = 0x78;
  const extmax = 0x90;
  const ltscale = 0x132;
  const textsize = 0x13a;
  for (var i = 0; i < 3; i++) {
    bytes.setFloat64(extmin + i * 8, i + 1.0, Endian.little);
    bytes.setFloat64(extmax + i * 8, i + 4.0, Endian.little);
  }
  bytes.setFloat64(ltscale, 2.5, Endian.little);
  bytes.setFloat64(textsize, 0.3, Endian.little);
  // Entity at 0x200.
  data[0x200] = 1;
  bytes.setUint16(0x202, 58, Endian.little);
  const doubles = [2.0, 3.0, 4.0, 3.0, 4.0, 5.0];
  for (var i = 0; i < doubles.length; i++) {
    bytes.setFloat64(0x208 + i * 8, doubles[i], Endian.little);
  }
  return data;
}

/// An AC1009 file with an empty-named BLOCK entity and a BLOCK table record
/// that carries the name. Only the table's block offset can associate them.
Uint8List _blockFile() {
  final base = _file();
  final data = Uint8List(0x400)..setRange(0, base.length, base);
  final bytes = ByteData.sublistView(data);
  const blockTableAddress = 0x1a0;
  const blocksStart = 0x220;
  const blockSize = 26; // BLOCK + base point + CRC
  const lineSize = 58;
  const endblkSize = 10;

  // BLOCK table header: size 45 (R11 includes used + block_entity + flag2).
  bytes.setUint16(0x2c, 45, Endian.little);
  bytes.setInt16(0x2c + 2, 1, Endian.little);
  bytes.setUint16(0x2c + 4, 0, Endian.little);
  bytes.setUint32(0x2c + 6, blockTableAddress, Endian.little);
  data[blockTableAddress] = 0; // flag
  data[blockTableAddress + 1] = 'B'.codeUnitAt(0);
  bytes.setInt16(blockTableAddress + 33, -1, Endian.little); // used
  bytes.setUint32(blockTableAddress + 35, 0, Endian.little); // block offset

  // Empty entity section; the interesting entity is inside the block section.
  bytes.setUint32(0x14, 0x80, Endian.little);
  bytes.setUint32(0x18, 0x80, Endian.little);
  bytes.setUint32(0x1c, blocksStart, Endian.little);
  bytes.setUint32(0x20, blockSize + lineSize + endblkSize, Endian.little);

  // BLOCK at blocksStart: empty name, base (3, 4).
  data[blocksStart] = 12;
  bytes.setUint16(blocksStart + 2, blockSize, Endian.little);
  bytes.setFloat64(blocksStart + 8, 3, Endian.little);
  bytes.setFloat64(blocksStart + 16, 4, Endian.little);

  final lineAt = blocksStart + blockSize;
  data[lineAt] = 1;
  bytes.setUint16(lineAt + 2, lineSize, Endian.little);
  const doubles = [2.0, 3.0, 4.0, 3.0, 4.0, 5.0];
  for (var i = 0; i < doubles.length; i++) {
    bytes.setFloat64(lineAt + 8 + i * 8, doubles[i], Endian.little);
  }

  final endblkAt = lineAt + lineSize;
  data[endblkAt] = 13;
  bytes.setUint16(endblkAt + 2, endblkSize, Endian.little);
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

  test('associates an empty-named BLOCK entity by its table offset', () {
    final drawing = R11Reader.read(_blockFile());
    expect(drawing.blocks[1]?.name, 'B');
    expect(drawing.blocks[1]?.baseX, 3);
    expect(drawing.blocks[1]?.baseY, 4);
    final line = drawing.entities.single;
    expect(line.typeName, 'LINE');
    expect(line.entmode, 0);
    expect(line.ownerHandle, 1);
  });

  test('reads a SHAPE shape number, rotation and style index', () {
    final drawing = R11Reader.read(_shapeFile());
    final shape = drawing.entities.single;
    expect(shape.typeName, 'SHAPE');
    expect(shape.type, 0x21);
    expect(shape.values, [6.0, 7.0, 2.0, 131.0, 0.5, 1.0, 0.0]);
    expect(shape.textStyleHandle, 1); // synthetic handle: index + 1
    final document = dwgToDocument(drawing);
    final mapped = document.entities.whereType<ShapeEntity>().single;
    expect(mapped.position, const Vec2(6, 7));
    expect(mapped.size, 2);
    expect(mapped.rotation, 0.5);
    expect(mapped.shapeNumber, 131);
  });

  test('reads the dimension and point tail of the header variables', () {
    final header = R11Reader.read(_tailHeaderFile()).headerVariables;
    expect(header['TEXTSTYLE'], [2, 1]);
    expect(header['DIMSCALE'], 1.5);
    expect(header['DIMASZ'], 0.25);
    expect(header['DIMEXO'], 0.125);
    expect(header['DIMDLI'], 0.5);
    expect(header['DIMEXE'], 0.375);
    expect(header['DIMTP'], 0.0625);
    expect(header['DIMTM'], 0.125);
    expect(header['DIMTXT'], 0.2);
    expect(header['DIMCEN'], 0.1);
    expect(header['DIMTSZ'], 0);
    expect(header['ELEVATION'], 1.5);
    expect(header['THICKNESS'], 0.25);
    expect(header['VIEWDIR'], [0.0, 0.0, 1.0]);
    expect(header['PDMODE'], 34);
    expect(header['PDSIZE'], 2.5);
    expect(header['PLINEWID'], 0.75);
    expect(header['USERI1'], 7);
    expect(header['USERR1'], 4.5);
    expect(header['MAXACTVP'], 16);
    expect(header['DIMGAP'], 0.123);
    expect(header['VISRETAIN'], 1);
  });

  test('builds the legacy dimension style from the header', () {
    final drawing = R11Reader.read(_tailHeaderFile());
    final dimension = drawing.dimStyles[1];
    expect(dimension?.name, 'Legacy');
    expect(dimension?.values['DIMTXT'], 0.2);
    expect(dimension?.values['DIMASZ'], 0.25);
    expect(dimension?.values['DIMEXO'], 0.125);
    expect(dimension?.values['DIMEXE'], 0.375);
    expect(dimension?.values['DIMSCALE'], 1.5);
    expect(dimension?.values['DIMGAP'], 0.123);
    final document = dwgToDocument(drawing);
    expect(document.dimStyles['Legacy']?.textHeight, 0.2);
    expect(document.dimStyles['Legacy']?.arrowSize, 0.25);
  });

  test('stops at the header-variable count gate', () {
    // R2.10 declares 83 variables: the tail ends after BLIPMODE, so the
    // reader must not consume the entity section that follows it.
    final header = R11Reader.read(
      _tailHeaderFile(numHeaderVars: 83),
    ).headerVariables;
    expect(header['DIMSCALE'], 1.5);
    expect(header['ELEVATION'], 1.5);
    expect(header.containsKey('PDMODE'), isFalse);
    expect(header.containsKey('USERR1'), isFalse);
  });

  test('stops before PDMODE when the header declares 101 variables', () {
    final header = R11Reader.read(
      _tailHeaderFile(numHeaderVars: 101),
    ).headerVariables;
    expect(header['DIMSCALE'], 1.5);
    expect(header.containsKey('PDMODE'), isFalse);
    expect(header.containsKey('PDSIZE'), isFalse);
    expect(header.containsKey('USERR1'), isFalse);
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

  test('reads the leading header variables and the current layer', () {
    final drawing = R11Reader.read(_headerFile());
    final header = drawing.headerVariables;
    expect(header['EXTMIN'], [1.0, 2.0, 3.0]);
    expect(header['EXTMAX'], [4.0, 5.0, 6.0]);
    expect(header['LTSCALE'], 2.5);
    expect(header['TEXTSIZE'], 0.3);
    expect(header['CLAYER'], [8, 1]);
    expect(drawing.entities.single.typeName, 'LINE');
  });

  test('AC1.40 reads its header variables', () {
    final header = R11Reader.read(_r14File()).headerVariables;
    expect(header['EXTMIN'], [1.0, 2.0, 0.0]);
    expect(header['EXTMAX'], [4.0, 5.0, 0.0]);
    expect(header['TEXTSIZE'], 0.75);
    expect(header['TRACEWID'], 0.2);
    expect(header['CLAYER'], [2, 1]);
    expect(header['CECOLOR'], 7);
    expect(header['SNAPUNIT'], [1.0, 1.0]);
    expect(header['GRIDUNIT'], [0.0, 0.0]);
    expect(header['LUNITS'], 2);
    expect(header['LUPREC'], 4);
    expect(header['DIMTOL'], 1);
    expect(header['AXISUNIT'], [0.0, 0.25]);
    expect(header['SKETCHINC'], 0.1);
    expect(header['FILLETRAD'], 0.5);
    expect(header['numentities'], 1);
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
