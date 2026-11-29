import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 MLINESTYLE object (type 0x49).
///
/// R2000 stores each parallel line's linetype as a signed LTYPE table index;
/// 32767 is ByLayer. The style's geometry survives even when the caller does
/// not resolve a named linetype, because the offsets and colours are written
/// in full.
Uint8List encodeMlineStyleObject({
  required int handle,
  required int owner,
  required int reactor,
  required MlineStyleDef style,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, 0x49);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, style.name);
  writeTv(data, style.description);
  data.bs(style.flag);
  _cmc(data, style.fillColor);
  data.bd(style.startAngle);
  data.bd(style.endAngle);
  data.rc(style.lines.length);
  for (final line in style.lines) {
    data.bd(line.offset);
    _cmc(data, line.color);
    // R2000 stores an index, not a handle. ByLayer keeps the default.
    data.bs(32767);
  }
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}

void _cmc(DwgBitWriter data, CadColor color) {
  final index = switch (color.kind) {
    ColorKind.indexed => color.value.clamp(0, 255),
    ColorKind.byBlock => 0,
    ColorKind.byLayer => 256,
    ColorKind.trueColor => 256,
  };
  data.bs(index);
}
