import 'dart:typed_data';

import 'dwg_crc.dart';
import 'template_layout.dart';

/// Builds a fresh R2000 container around the template's seed objects.
///
/// The template is used as an object library, not as a file layout: its header
/// may be re-encoded, replaced objects are dropped, and the remaining object
/// bytes are copied into a new object region. Sections are laid out once in a
/// canonical order, so there is no dead header or padding to grow into.
Uint8List assembleR2000Container({
  required Uint8List source,
  required R2000TemplateLayout layout,
  required Uint8List headerSection,
  required Uint8List? classesSection,
  required int? classesSize,
  required List<Uint8List> appended,
  required List<int> appendedHandles,
  required Set<int> replacedHandles,
  required Uint8List Function(int Function(int handle) offsetOf) buildHandles,
}) {
  final sections = layout.sections;
  final header = sections.firstWhere((section) => section.number == 0);
  final classes = sections.firstWhere((section) => section.number == 1);
  final handles = sections.firstWhere((section) => section.number == 2);
  final prefix = source.sublist(0, header.address);
  final classBytes =
      classesSection ??
      source.sublist(classes.address, classes.address + classes.size);
  final classLocatorSize = classesSize ?? classes.size;

  final objects = [...layout.objects]
    ..sort((a, b) => a.offset.compareTo(b.offset));

  var cursor = prefix.length + headerSection.length + classBytes.length;
  final objectCopies = <Uint8List>[];
  final offsets = <int, int>{};
  for (var i = 0; i < objects.length; i++) {
    final object = objects[i];
    if (replacedHandles.contains(object.handle)) continue;
    final end = i + 1 < objects.length
        ? objects[i + 1].offset
        : handles.address;
    final bytes = source.sublist(object.offset, end);
    offsets[object.handle] = cursor;
    objectCopies.add(bytes);
    cursor += bytes.length;
  }
  for (var i = 0; i < appended.length; i++) {
    offsets[appendedHandles[i]] = cursor;
    cursor += appended[i].length;
  }

  final handlesBytes = buildHandles((handle) => offsets[handle] ?? 0);
  final handlesAddress = cursor;
  cursor += handlesBytes.length;

  final extraSections = <({int number, int address, Uint8List bytes})>[];
  for (final section in sections) {
    if (section.number < 3 || section.size <= 0) continue;
    extraSections.add((
      number: section.number,
      address: cursor,
      bytes: source.sublist(section.address, section.address + section.size),
    ));
    cursor += section.size;
  }

  final out = Uint8List(cursor);
  var at = 0;
  void put(Uint8List bytes) {
    out.setRange(at, at + bytes.length, bytes);
    at += bytes.length;
  }

  put(prefix);
  put(headerSection);
  put(classBytes);
  for (final copy in objectCopies) {
    put(copy);
  }
  for (final object in appended) {
    put(object);
  }
  put(handlesBytes);
  for (final extra in extraSections) {
    put(extra.bytes);
  }

  _patchSection(out, 0, prefix.length, headerSection.length);
  _patchSection(out, 1, prefix.length + headerSection.length, classLocatorSize);
  _patchSection(out, 2, handlesAddress, handlesBytes.length);
  for (final extra in extraSections) {
    _patchSection(out, extra.number, extra.address, extra.bytes.length);
  }
  _patchHeaderCrc(out);
  return out;
}

void _patchSection(Uint8List data, int number, int address, int size) {
  final count = _u32(data, 0x15);
  for (var i = 0; i < count; i++) {
    final at = 0x19 + i * 9;
    if (data[at] != number) continue;
    _writeU32(data, at + 1, address);
    _writeU32(data, at + 5, size);
    return;
  }
}

void _patchHeaderCrc(Uint8List out) {
  final count = _u32(out, 0x15);
  final at = 0x19 + count * 9;
  if (at + 2 > out.length) return;
  final crc = dwgCrc16(0xc0c1, out, 0, at);
  out[at] = crc & 0xff;
  out[at + 1] = (crc >> 8) & 0xff;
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
