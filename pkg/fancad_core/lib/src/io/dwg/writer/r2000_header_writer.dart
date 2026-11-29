import 'dart:convert';
import 'dart:typed_data';

import 'bit_writer.dart';
import 'dwg_crc.dart';

/// Re-encodes the R2000 header section from field values.
///
/// The template is a bridge for classes and objects, but its header is a bit
/// stream whose widths depend on the values. Rather than patching inside the
/// template's spare bytes, this writes a fresh header section at the end of
/// the file and points the section locator at it. Classes and objects keep
/// their offsets, and any header value can change width safely.
Uint8List encodeR2000HeaderSection(
  Uint8List source,
  Map<String, Object?> values,
) {
  final writer = DwgBitWriter();
  _writeVariables(writer, values);
  final data = writer.finish();
  final location = _sectionRecord(source, 0);
  final original = location == null ? 0 : _u32(source, location + 1);
  final originalSize = location == null ? 0 : _u32(source, location + 5);

  final section = Uint8List(20 + data.length + 2 + 16);
  // Keep the template's sentinels so a future template change carries over
  // without hard-coding the sequences here.
  if (original + 16 <= source.length) {
    section.setRange(0, 16, source, original);
  }
  _writeU32(section, 16, data.length);
  section.setRange(20, 20 + data.length, data);
  final crc = dwgCrc16(0xc0c1, section, 16, 20 + data.length);
  section[20 + data.length] = crc & 0xff;
  section[21 + data.length] = (crc >> 8) & 0xff;
  final end = original + originalSize - 16;
  if (originalSize >= 16 && end >= 0 && end + 16 <= source.length) {
    section.setRange(22 + data.length, section.length, source, end);
  }
  return section;
}

Uint8List writeR2000HeaderSection(
  Uint8List source,
  Map<String, Object?> values,
) {
  final section = encodeR2000HeaderSection(source, values);
  final location = _sectionRecord(source, 0);
  if (location == null) return source;

  final out = Uint8List(source.length + section.length)
    ..setRange(0, source.length, source)
    ..setRange(source.length, source.length + section.length, section);
  _writeU32(out, location + 1, source.length);
  _writeU32(out, location + 5, section.length);
  return out;
}

void _writeVariables(DwgBitWriter w, Map<String, Object?> v) {
  double d(String name) => (v[name] as num?)?.toDouble() ?? 0;
  int i(String name) => (v[name] as num?)?.toInt() ?? 0;
  String s(String name) => v[name] is String ? v[name] as String : '';
  void b(String name) => w.b(i(name) != 0);
  void bs(String name) => w.bs(i(name));
  void bsd(String name) {
    final value = i(name);
    w.bs(value < 0 ? value & 0xffff : value);
  }

  void bl(String name) => w.bl(i(name));
  void bd(String name) => w.bd(d(name));
  void tv(String name) => _tv(w, s(name));
  void handle(String name) {
    final raw = v[name];
    if (raw is List && raw.length >= 2) {
      w.h((raw[1] as num?)?.toInt() ?? 0, code: (raw[0] as num?)?.toInt() ?? 0);
    } else {
      w.h(0);
    }
  }

  void p3(String name) {
    final raw = v[name];
    for (var axis = 0; axis < 3; axis++) {
      final value = raw is List && axis < raw.length ? raw[axis] : 0;
      w.bd((value as num?)?.toDouble() ?? 0);
    }
  }

  void p2rd(String name) {
    final raw = v[name];
    for (var axis = 0; axis < 2; axis++) {
      final value = raw is List && axis < raw.length ? raw[axis] : 0;
      w.rd((value as num?)?.toDouble() ?? 0);
    }
  }

  void timebll(String name) {
    final raw = v[name];
    final days = raw is List && raw.isNotEmpty ? raw[0] : 0;
    final ms = raw is List && raw.length > 1 ? raw[1] : 0;
    w.bl((days as num?)?.toInt() ?? 0);
    w.bl((ms as num?)?.toInt() ?? 0);
  }

  void cmc(String name) => w.bs(i(name));

  bd('unit1_ratio');
  bd('unit2_ratio');
  bd('unit3_ratio');
  bd('unit4_ratio');
  tv('unit1_name');
  tv('unit2_name');
  tv('unit3_name');
  tv('unit4_name');
  bl('unknown_8');
  bl('unknown_9');
  handle('VX_TABLE_RECORD');

  b('DIMASO');
  b('DIMSHO');
  b('PLINEGEN');
  b('ORTHOMODE');
  b('REGENMODE');
  b('FILLMODE');
  b('QTEXTMODE');
  b('PSLTSCALE');
  b('LIMCHECK');
  b('USRTIMER');
  b('SKPOLY');
  b('ANGDIR');
  b('SPLFRAME');
  b('MIRRTEXT');
  b('WORLDVIEW');
  b('TILEMODE');
  b('PLIMCHECK');
  b('VISRETAIN');
  b('DISPSILH');
  b('PELLIPSE');

  bs('PROXYGRAPHICS');
  bsd('TREEDEPTH');
  bs('LUNITS');
  bs('LUPREC');
  bs('AUNITS');
  bs('AUPREC');
  bs('ATTMODE');
  bs('PDMODE');
  for (final name in const ['USERI1', 'USERI2', 'USERI3', 'USERI4', 'USERI5']) {
    bsd(name);
  }
  for (final name in const [
    'SPLINESEGS',
    'SURFU',
    'SURFV',
    'SURFTYPE',
    'SURFTAB1',
    'SURFTAB2',
    'SPLINETYPE',
    'SHADEDGE',
    'SHADEDIF',
    'UNITMODE',
    'MAXACTVP',
    'ISOLINES',
    'CMLJUST',
    'TEXTQLTY',
  ]) {
    bs(name);
  }

  for (final name in const [
    'LTSCALE',
    'TEXTSIZE',
    'TRACEWID',
    'SKETCHINC',
    'FILLETRAD',
    'THICKNESS',
    'ANGBASE',
    'PDSIZE',
    'PLINEWID',
    'USERR1',
    'USERR2',
    'USERR3',
    'USERR4',
    'USERR5',
    'CHAMFERA',
    'CHAMFERB',
    'CHAMFERC',
    'CHAMFERD',
    'FACETRES',
    'CMLSCALE',
    'CELTSCALE',
  ]) {
    bd(name);
  }
  tv('MENU');
  timebll('TDUCREATE');
  timebll('TDUUPDATE');
  timebll('TDINDWG');
  timebll('TDUSRTIMER');
  cmc('CECOLOR');
  handle('HANDSEED');
  handle('CLAYER');
  handle('TEXTSTYLE');
  handle('CELTYPE');
  handle('DIMSTYLE');
  handle('CMLSTYLE');

  bd('PSVPSCALE');
  p3('PINSBASE');
  p3('PEXTMIN');
  p3('PEXTMAX');
  p2rd('PLIMMIN');
  p2rd('PLIMMAX');
  bd('PELEVATION');
  p3('PUCSORG');
  p3('PUCSXDIR');
  p3('PUCSYDIR');
  handle('PUCSNAME');
  handle('PUCSORTHOREF');
  bs('PUCSORTHOVIEW');
  handle('PUCSBASE');
  p3('PUCSORGTOP');
  p3('PUCSORGBOTTOM');
  p3('PUCSORGLEFT');
  p3('PUCSORGRIGHT');
  p3('PUCSORGFRONT');
  p3('PUCSORGBACK');

  p3('INSBASE');
  p3('EXTMIN');
  p3('EXTMAX');
  p2rd('LIMMIN');
  p2rd('LIMMAX');
  bd('ELEVATION');
  p3('UCSORG');
  p3('UCSXDIR');
  p3('UCSYDIR');
  handle('UCSNAME');
  handle('UCSORTHOREF');
  bs('UCSORTHOVIEW');
  handle('UCSBASE');
  p3('UCSORGTOP');
  p3('UCSORGBOTTOM');
  p3('UCSORGLEFT');
  p3('UCSORGRIGHT');
  p3('UCSORGFRONT');
  p3('UCSORGBACK');
  tv('DIMPOST');
  tv('DIMAPOST');

  for (final name in const [
    'DIMSCALE',
    'DIMASZ',
    'DIMEXO',
    'DIMDLI',
    'DIMEXE',
    'DIMRND',
    'DIMDLE',
    'DIMTP',
    'DIMTM',
  ]) {
    bd(name);
  }
  for (final name in const [
    'DIMTOL',
    'DIMLIM',
    'DIMTIH',
    'DIMTOH',
    'DIMSE1',
    'DIMSE2',
  ]) {
    b(name);
  }
  for (final name in const ['DIMTAD', 'DIMZIN', 'DIMAZIN']) {
    bs(name);
  }
  for (final name in const [
    'DIMTXT',
    'DIMCEN',
    'DIMTSZ',
    'DIMALTF',
    'DIMLFAC',
    'DIMTVP',
    'DIMTFAC',
    'DIMGAP',
    'DIMALTRND',
  ]) {
    bd(name);
  }
  b('DIMALT');
  bs('DIMALTD');
  b('DIMTOFL');
  b('DIMSAH');
  b('DIMTIX');
  b('DIMSOXD');
  cmc('DIMCLRD');
  cmc('DIMCLRE');
  cmc('DIMCLRT');
  for (final name in const [
    'DIMADEC',
    'DIMDEC',
    'DIMTDEC',
    'DIMALTU',
    'DIMALTTD',
    'DIMAUNIT',
    'DIMFRAC',
    'DIMLUNIT',
    'DIMDSEP',
    'DIMTMOVE',
    'DIMJUST',
  ]) {
    bs(name);
  }
  b('DIMSD1');
  b('DIMSD2');
  for (final name in const ['DIMTOLJ', 'DIMTZIN', 'DIMALTZ', 'DIMALTTZ']) {
    bs(name);
  }
  b('DIMUPT');
  bs('DIMATFIT');
  for (final name in const [
    'DIMTXSTY',
    'DIMLDRBLK',
    'DIMBLK',
    'DIMBLK1',
    'DIMBLK2',
  ]) {
    handle(name);
  }
  bsd('DIMLWD');
  bsd('DIMLWE');

  for (final name in const [
    'BLOCK_CONTROL_OBJECT',
    'LAYER_CONTROL_OBJECT',
    'STYLE_CONTROL_OBJECT',
    'LTYPE_CONTROL_OBJECT',
    'VIEW_CONTROL_OBJECT',
    'UCS_CONTROL_OBJECT',
    'VPORT_CONTROL_OBJECT',
    'APPID_CONTROL_OBJECT',
    'DIMSTYLE_CONTROL_OBJECT',
    'VX_CONTROL_OBJECT',
    'DICTIONARY_ACAD_GROUP',
    'DICTIONARY_ACAD_MLINESTYLE',
    'DICTIONARY_NAMED_OBJECT',
  ]) {
    handle(name);
  }

  bs('TSTACKALIGN');
  bs('TSTACKSIZE');
  tv('HYPERLINKBASE');
  tv('STYLESHEET');
  for (final name in const [
    'DICTIONARY_LAYOUT',
    'DICTIONARY_PLOTSETTINGS',
    'DICTIONARY_PLOTSTYLENAME',
  ]) {
    handle(name);
  }

  bl('FLAGS');
  bs('INSUNITS');
  bs('CEPSNTYPE');
  if (i('CEPSNTYPE') == 3) handle('CPSNID');
  tv('FINGERPRINTGUID');
  tv('VERSIONGUID');

  for (final name in const [
    'BLOCK_RECORD_PSPACE',
    'BLOCK_RECORD_MSPACE',
    'LTYPE_BYLAYER',
    'LTYPE_BYBLOCK',
    'LTYPE_CONTINUOUS',
  ]) {
    handle(name);
  }
  for (final name in const [
    'unknown_54',
    'unknown_55',
    'unknown_56',
    'unknown_57',
  ]) {
    bs(name);
  }
}

void _tv(DwgBitWriter writer, String value) {
  final wide = value.codeUnits.any((unit) => unit > 0xff);
  final bytes = wide ? utf8.encode(value) : Uint8List.fromList(value.codeUnits);
  writer.bs(bytes.length);
  for (final byte in bytes) {
    writer.rc(byte);
  }
}

int? _sectionRecord(Uint8List data, int number) {
  if (data.length < 0x19) return null;
  final count = _u32(data, 0x15);
  if (count == 0 || count > 8 || 0x19 + count * 9 > data.length) return null;
  for (var i = 0; i < count; i++) {
    final at = 0x19 + i * 9;
    if (data[at] == number) return at;
  }
  return null;
}

int _u32(Uint8List data, int at) =>
    data[at] |
    (data[at + 1] << 8) |
    (data[at + 2] << 16) |
    (data[at + 3] << 24);

void _writeU32(Uint8List data, int at, int value) {
  data[at] = value & 0xff;
  data[at + 1] = (value >> 8) & 0xff;
  data[at + 2] = (value >> 16) & 0xff;
  data[at + 3] = (value >> 24) & 0xff;
}
