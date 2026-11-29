import 'dart:typed_data';

import '../dwg_reader.dart';

/// Patches the R2000 template's header variables in place.
///
/// The template stores `PDMODE`, `PDSIZE` and `INSUNITS` in compact forms that
/// occupy only a few bits. The header section has spare bytes at its end, so a
/// wider encoding can be spliced in without moving the section or any object.
/// Patching preserves the bitstream that follows, including handles and the
/// per-entity defaults.
Uint8List? patchR2000HeaderVariables(
  Uint8List source, {
  required Map<String, Object?> current,
  int? pointMode,
  double? pointSize,
  int? insertionUnits,
}) {
  final positions = DwgReader.headerBitPositions(source);
  final region = _headerRegion(source);
  if (region == null || positions.isEmpty) return null;
  final dataStartBit = region.start * 8;
  final originalBits = region.size * 8;

  final patches = <({int start, int oldWidth, List<int> bits})>[];
  var insertedBits = 0;
  void add(String name, int oldWidth, List<int> bits, {required bool changed}) {
    if (!changed) return;
    final at = positions[name];
    if (at == null) return;
    final start = at - dataStartBit;
    if (start < 0 || start + oldWidth > originalBits) return;
    insertedBits += bits.length - oldWidth;
    patches.add((start: start, oldWidth: oldWidth, bits: bits));
  }

  final mode = current['PDMODE'];
  final size = current['PDSIZE'];
  final units = current['INSUNITS'];
  final modeNow = mode is num ? mode.toInt() : 0;
  final sizeNow = size is num ? size.toDouble() : 0.0;
  final unitsNow = units is num ? units.toInt() : 0;

  if (pointMode != null && pointMode != modeNow) {
    add('PDMODE', _bsWidth(modeNow), _bsBits(pointMode), changed: true);
  }
  if (pointSize != null && pointSize != sizeNow) {
    add('PDSIZE', _bdWidth(sizeNow), _bdBits(pointSize), changed: true);
  }
  if (insertionUnits != null && insertionUnits != unitsNow) {
    add('INSUNITS', _bsWidth(unitsNow), _bsBits(insertionUnits), changed: true);
  }
  if (patches.isEmpty) return source;

  // Patch from the end backwards so each insertion keeps the earlier offsets.
  patches.sort((a, b) => b.start.compareTo(a.start));
  final bits = _bitsOf(source, region.start, region.maxSize);
  for (final patch in patches) {
    bits.replaceRange(patch.start, patch.start + patch.oldWidth, patch.bits);
  }
  final newBits = originalBits + insertedBits;
  if (newBits > region.maxSize * 8) {
    // The tail padding is smaller than the new encodings. Leave the template
    // untouched rather than shifting the classes and object sections.
    return null;
  }
  final out = _writeSectionBits(
    source,
    region.start,
    bits.sublist(0, newBits),
    region.maxSize,
  );
  ByteData.sublistView(
    out,
  ).setUint32(region.sizeField, newBits ~/ 8, Endian.little);
  return out;
}

({int start, int size, int sizeField, int maxSize})? _headerRegion(
  Uint8List data,
) {
  if (data.length < 0x19) return null;
  final view = ByteData.sublistView(data);
  final count = view.getUint32(0x15, Endian.little);
  if (count == 0 || count > 8 || 0x19 + count * 9 > data.length) return null;
  for (var i = 0; i < count; i++) {
    final at = 0x19 + i * 9;
    if (data[at] != 0) continue; // AcDb:Header is section 0
    final address = view.getUint32(at + 1, Endian.little);
    final sectionSize = view.getUint32(at + 5, Endian.little);
    if (address + 20 > data.length) return null;
    final maxSize = sectionSize > 20 ? sectionSize - 20 : 0;
    var size = view.getUint32(address + 16, Endian.little);
    if (size <= 0 || size > maxSize || address + 20 + size > data.length) {
      size = maxSize;
    }
    if (size <= 0) return null;
    return (
      start: address + 20,
      size: size,
      sizeField: address + 16,
      maxSize: maxSize,
    );
  }
  return null;
}

int _bsWidth(int value) {
  if (value == 0 || value == 256) return 2;
  if (value >= 0 && value < 256) return 10;
  return 18;
}

int _bdWidth(double value) => value == 0 || value == 1 ? 2 : 66;

List<int> _bitsOf(Uint8List data, int start, int size) {
  final bits = <int>[];
  for (var i = 0; i < size; i++) {
    final byte = data[start + i];
    for (var shift = 7; shift >= 0; shift--) {
      bits.add((byte >> shift) & 1);
    }
  }
  return bits;
}

Uint8List _writeSectionBits(
  Uint8List source,
  int start,
  List<int> bits,
  int size,
) {
  final out = Uint8List.fromList(source);
  for (var i = 0; i < bits.length ~/ 8; i++) {
    var byte = 0;
    for (var shift = 0; shift < 8; shift++) {
      byte = (byte << 1) | bits[i * 8 + shift];
    }
    out[start + i] = byte;
  }
  final used = bits.length ~/ 8;
  if (used < size) out.fillRange(start + used, start + size, 0);
  return out;
}

List<int> _bsBits(int value) {
  if (value >= 0 && value < 256) {
    return [0, 1, ..._bitsOfValue(value, 8)];
  }
  return [0, 0, ..._bitsOfValue(value & 0xffff, 16)];
}

List<int> _bdBits(double value) {
  if (value == 0) return const [1, 0];
  if (value == 1) return const [0, 1];
  final data = ByteData(8)..setFloat64(0, value, Endian.little);
  final bits = <int>[0, 0];
  for (var i = 0; i < 8; i++) {
    bits.addAll(_bitsOfValue(data.getUint8(i), 8));
  }
  return bits;
}

List<int> _bitsOfValue(int value, int count) => [
  for (var shift = count - 1; shift >= 0; shift--) (value >> shift) & 1,
];
