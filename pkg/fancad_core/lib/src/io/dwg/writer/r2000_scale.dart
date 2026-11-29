import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 SCALE object.
///
/// SCALE is a class object (AutoCAD class `AcDbScale`); [type] is the class
/// number assigned by the rebuilt classes section.
Uint8List encodeScaleObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadScale scale,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  data.bs(scale.flag & 0xffff);
  writeTv(data, scale.name);
  data.bd(scale.paperUnits);
  data.bd(scale.drawingUnits);
  data.b(scale.isUnitScale);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
