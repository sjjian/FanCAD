import 'dart:typed_data';

import '../../text_codepage.dart' show decodeTextCodepage;
import 'r11_header.dart';

/// One record in an R11/R12 pointer table.
class R11TableRecord {
  R11TableRecord({
    required this.table,
    required this.index,
    required this.flag,
    required this.name,
    this.values = const {},
  });

  final String table;
  final int index;
  final int flag;
  final String name;
  final Map<String, Object?> values;

  Map<String, Object?> toJson() => {
    'table': table,
    'index': index,
    'flag': flag,
    'name': name,
    ...values,
  };
}

/// The five pointer tables in an R10/R11/R12 file: BLOCK, LAYER, STYLE, LTYPE
/// and VIEW.
///
/// Records are fixed-size. R11/R12 append a two-byte CRC and store the `used`
/// index after the name; R10 has neither. The layouts below are the pre-R13
/// variants from the DWG specification; R13+ names and handles are different.
class R11Tables {
  R11Tables._(this.records);

  final List<R11TableRecord> records;

  static R11Tables empty() => R11Tables._(<R11TableRecord>[]);

  static R11Tables parse(Uint8List data, R11Header header, {int codepage = 0}) {
    final records = <R11TableRecord>[];
    final hasCrc = header.version >= 11;
    for (final table in header.tables) {
      if (table.number <= 0 || table.size <= 2) continue;
      final dataSize = hasCrc ? table.size - 2 : table.size;
      for (var i = 0; i < table.number; i++) {
        final start = table.address + i * table.size;
        if (start + dataSize > data.length) break;
        final record = _record(
          table.name,
          i,
          ByteData.sublistView(data, start, start + dataSize),
          blockBase: header.blocksStart,
          hasUsed: hasCrc,
          codepage: codepage,
        );
        if (record != null) records.add(record);
      }
    }
    return R11Tables._(records);
  }

  static R11TableRecord? _record(
    String table,
    int index,
    ByteData bytes, {
    required int blockBase,
    required bool hasUsed,
    required int codepage,
  }) {
    final cursor = _Cursor(bytes, codepage);
    final flag = cursor.u8();
    final name = cursor.fixedString(32);
    final used = hasUsed ? cursor.i16() : -1;
    switch (table) {
      case 'BLOCK':
        final blockOffset = cursor.u32();
        final relative = blockOffset & 0x3fffffff;
        return R11TableRecord(
          table: table,
          index: index,
          flag: flag,
          name: name,
          values: {
            'used': used,
            'block_offset': relative,
            'block_address': blockBase + relative,
            // Only R11/R12 carry the block-entity and second flag words.
            if (hasUsed) 'block_entity': cursor.i16(),
            if (hasUsed) 'flag2': cursor.i16(),
            if (!hasUsed && cursor.remaining > 0) 'unknown': cursor.u8(),
          },
        );
      case 'LAYER':
        final color = cursor.u16();
        final ltype = cursor.u16();
        return R11TableRecord(
          table: table,
          index: index,
          flag: flag,
          name: name,
          values: {
            'used': used,
            'color': color & 0xff,
            'color_raw': color,
            'ltype_index': ltype,
            // R2.6 appends a second flag byte.
            if (!hasUsed && cursor.remaining > 0) 'flag0': cursor.u8(),
          },
        );
      case 'STYLE':
        final textSize = cursor.f64();
        final widthFactor = cursor.f64();
        final obliqueAngle = cursor.f64();
        final generation = cursor.u8();
        final lastHeight = cursor.f64();
        final fontFile = cursor.fixedString(64);
        // R2.10 stores a 130-byte STYLE record without a big font; R2.6 and
        // R9+ include it.
        final bigFontFile = cursor.remaining >= 64
            ? cursor.fixedString(64)
            : '';
        return R11TableRecord(
          table: table,
          index: index,
          flag: flag,
          name: name,
          values: {
            'used': used,
            'text_size': textSize,
            'width_factor': widthFactor,
            'oblique_angle': obliqueAngle,
            'generation': generation,
            'last_height': lastHeight,
            'font_file': fontFile,
            'bigfont_file': bigFontFile,
          },
        );
      case 'LTYPE':
        final description = cursor.fixedString(48);
        final alignment = cursor.u8();
        final numDashes = cursor.u8();
        final patternLength = cursor.f64();
        final dashes = [for (var i = 0; i < 12; i++) cursor.f64()];
        if (cursor.remaining > 0) cursor.u8(); // R2.6 trailing byte
        return R11TableRecord(
          table: table,
          index: index,
          flag: flag,
          name: name,
          values: {
            'used': used,
            'description': description,
            'alignment': alignment,
            'num_dashes': numDashes,
            'pattern_length': patternLength,
            'dashes': dashes,
          },
        );
      case 'VIEW':
        // Rarely populated in the exported corpus. Keep the raw body so a
        // later pass can decode it without losing the record.
        return R11TableRecord(
          table: table,
          index: index,
          flag: flag,
          name: name,
          values: {'used': used},
        );
      default:
        return null;
    }
  }

  List<R11TableRecord> byTable(String table) => [
    for (final record in records)
      if (record.table == table) record,
  ];

  Map<String, Object?> toJson() => {
    'records': [for (final record in records) record.toJson()],
  };
}

class _Cursor {
  _Cursor(this.bytes, this.codepage);

  final ByteData bytes;
  final int codepage;
  int offset = 0;

  int get remaining => bytes.lengthInBytes - offset;

  int u8() => bytes.getUint8(offset++);

  int u16() {
    final value = bytes.getUint16(offset, Endian.little);
    offset += 2;
    return value;
  }

  int i16() {
    final value = bytes.getInt16(offset, Endian.little);
    offset += 2;
    return value;
  }

  int u32() {
    final value = bytes.getUint32(offset, Endian.little);
    offset += 4;
    return value;
  }

  double f64() {
    final value = bytes.getFloat64(offset, Endian.little);
    offset += 8;
    return value;
  }

  String fixedString(int length) {
    final end = offset + length;
    var stop = offset;
    while (stop < end && bytes.getUint8(stop) != 0) {
      stop++;
    }
    final raw = bytes.buffer.asUint8List(
      bytes.offsetInBytes + offset,
      stop - offset,
    );
    final text = decodeTextCodepage(raw, codepage);
    offset = end;
    return text;
  }
}
