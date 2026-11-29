import 'dart:typed_data';

/// The fixed header of an R1.4-R12 (AC1.40–AC1009) DWG.
///
/// Pre-R13 files are not the R13+ object-map format. They start with this
/// header, a table of section headers and a run of entities rather than a
/// handle-addressed object stream. This type only reads the framing; the
/// entity and table decoders build on it.
class R11Header {
  R11Header._({
    required this.magic,
    required this.version,
    required this.maintRelease,
    required this.zeroOneOrThree,
    required this.numEntitySections,
    required this.sections,
    required this.numHeaderVars,
    required this.dwgVersion,
    required this.entitiesStart,
    required this.entitiesEnd,
    required this.blocksStart,
    required this.blocksSize,
    required this.extrasStart,
    required this.extrasSize,
    required this.tables,
    this.declaredEntityCount = -1,
  });

  /// `AC1.40`, `AC1003`, `AC2.10`, `AC1004`, `AC1006` or `AC1009`.
  final String magic;

  /// 1 for AC1.40, 2 for AC1003, 3 for AC2.10, 9 for AC1004, 10 for AC1006
  /// and 11 for AC1009.
  final int version;
  final int maintRelease;
  final int zeroOneOrThree;
  final int numEntitySections;
  final int sections;
  final int numHeaderVars;
  final int dwgVersion;
  final int entitiesStart;
  final int entitiesEnd;
  final int blocksStart;
  final int blocksSize;
  final int extrasStart;
  final int extrasSize;

  /// BLOCK, LAYER, STYLE, LTYPE, VIEW in file order.
  final List<R11SectionHeader> tables;

  /// The entity count declared in the header, or -1 when the format does not
  /// store one. R1.4 has no per-entity size, so its walker needs this.
  final int declaredEntityCount;

  static const int _headerStart = 0x0b;
  static const int _tablesStart = 0x2c;

  static const _versions = {
    'AC1.40': 1,
    'AC1003': 2, // R2.6
    'AC2.10': 3, // R2.10
    'AC1004': 9,
    'AC1006': 10,
    'AC1009': 11,
  };

  static int? versionOf(Uint8List data) {
    if (data.length < 6) return null;
    return _versions[String.fromCharCodes(data.sublist(0, 6))];
  }

  static bool supports(Uint8List data) =>
      data.length >= _tablesStart && versionOf(data) != null;

  factory R11Header.parse(Uint8List data) {
    final version = versionOf(data);
    if (version == null || data.length < _tablesStart) {
      throw const FormatException('not a supported pre-R13 DWG');
    }
    if (version == 1) return R11Header._parseR14(data);
    final bytes = ByteData.sublistView(data);
    final numEntitySections = bytes.getUint16(0x0d, Endian.little);
    final sections = bytes.getUint16(0x0f, Endian.little);
    final numHeaderVars = bytes.getUint16(0x11, Endian.little);
    var blocksSize = bytes.getUint32(0x20, Endian.little);
    var extrasSize = bytes.getUint32(0x28, Endian.little);
    // LibreDWG masks the high bits some writers leave in these sizes.
    if (blocksSize > 0xffffff) blocksSize &= 0xffffff;
    if (extrasSize > 0xffffff) extrasSize &= 0xffffff;
    final tables = <R11SectionHeader>[];
    for (var i = 0; i < 5; i++) {
      final at = _tablesStart + i * 10;
      if (at + 10 > data.length) break;
      tables.add(
        R11SectionHeader(
          name: const ['BLOCK', 'LAYER', 'STYLE', 'LTYPE', 'VIEW'][i],
          size: bytes.getUint16(at, Endian.little),
          number: bytes.getInt16(at + 2, Endian.little),
          flags: bytes.getUint16(at + 4, Endian.little),
          address: bytes.getUint32(at + 6, Endian.little),
        ),
      );
    }
    return R11Header._(
      magic: String.fromCharCodes(data.sublist(0, 6)),
      version: version,
      maintRelease: data[_headerStart],
      zeroOneOrThree: data[_headerStart + 1],
      numEntitySections: numEntitySections,
      sections: sections,
      numHeaderVars: numHeaderVars,
      dwgVersion: data[0x13],
      entitiesStart: bytes.getUint32(0x14, Endian.little),
      entitiesEnd: bytes.getUint32(0x18, Endian.little),
      blocksStart: bytes.getUint32(0x1c, Endian.little),
      blocksSize: blocksSize,
      extrasStart: bytes.getUint32(0x24, Endian.little),
      extrasSize: extrasSize,
      tables: tables,
    );
  }

  /// R1.4 has no fixed section header or pointer tables: the header variables
  /// start at 0x0c and stop after FILLETRAD, then the entity stream runs to
  /// the `dwg_size` stored inside those variables.
  factory R11Header._parseR14(Uint8List data) {
    final bytes = ByteData.sublistView(data);
    int u16(int at) => bytes.getUint16(at, Endian.little);
    int u32(int at) => bytes.getUint32(at, Endian.little);
    var at = 0x0c;
    at += 24; // INSBASE
    final dwgSize = u32(at);
    at += 4;
    final numEntities = u16(at);
    at += 2;
    at += 24 * 2; // EXTMIN, EXTMAX
    at += 16 * 2; // LIMMIN, LIMMAX
    at += 24; // VIEWCTR
    at += 8; // VIEWSIZE
    at += 2; // SNAPMODE
    at += 8; // SNAPUNIT.x (one RD before R2.0)
    at += 2; // GRIDMODE
    at += 8; // GRIDUNIT.x (one RD before R2.0)
    at += 2 * 3; // ORTHOMODE, REGENMODE, FILLMODE
    at += 8 * 2; // TEXTSIZE, TRACEWID
    at += 2; // CLAYER
    at += 2; // CECOLOR
    at += 128 * 2; // layer_colors
    at += 8 * 2; // DIMARROW, aspect_ratio
    at += 2 * 2; // LUNITS, LUPREC
    at += 2 * 2; // DIMTOL, DIMLIM
    at += 2; // AXISMODE
    at += 16; // AXISUNIT
    at += 8 * 2; // SKETCHINC, FILLETRAD
    if (dwgSize > data.length || at > dwgSize) {
      throw const FormatException('invalid R1.4 entity range');
    }
    return R11Header._(
      magic: 'AC1.40',
      version: 1,
      maintRelease: 0,
      zeroOneOrThree: 0,
      numEntitySections: 0,
      sections: 0,
      numHeaderVars: 0,
      dwgVersion: 3,
      entitiesStart: at,
      entitiesEnd: dwgSize,
      blocksStart: 0,
      blocksSize: 0,
      extrasStart: 0,
      extrasSize: 0,
      tables: const [],
      declaredEntityCount: numEntities,
    );
  }

  /// First byte after the fixed header and table headers; the header
  /// variables begin here.
  int get headerVariablesStart => _tablesStart + tables.length * 10;

  Map<String, Object?> toJson() => {
    'version': magic,
    'maint_rel_version': maintRelease,
    'zero_one_or_three': zeroOneOrThree,
    'numentity_sections': numEntitySections,
    'sections': sections,
    'numheader_vars': numHeaderVars,
    'dwg_version': dwgVersion,
    'entities_start': entitiesStart,
    'entities_end': entitiesEnd,
    'blocks_start': blocksStart,
    'blocks_size': blocksSize,
    'extras_start': extrasStart,
    'extras_size': extrasSize,
    'tables': [for (final table in tables) table.toJson()],
  };
}

/// One pointer-table header in an R11/R12 file.
class R11SectionHeader {
  const R11SectionHeader({
    required this.name,
    required this.size,
    required this.number,
    required this.flags,
    required this.address,
  });

  final String name;
  final int size;
  final int number;
  final int flags;
  final int address;

  Map<String, Object?> toJson() => {
    'name': name,
    'size': size,
    'number': number,
    'flags': flags,
    'address': address,
  };
}
