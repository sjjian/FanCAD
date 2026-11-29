import 'dart:typed_data';

import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 GROUP object (type 0x48).
///
/// The entity handles are the document ids; the DXF writer and reader both
/// use the same handle as entity identity.
Uint8List encodeGroupObject({
  required int handle,
  required int owner,
  required int reactor,
  required String name,
  required int unnamed,
  required int selectable,
  required List<int> entities,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, 0x48);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, name);
  data.bs(unnamed);
  data.bs(selectable);
  data.bl(entities.length);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  for (final entity in entities) {
    data.h(entity, code: 5);
  }
  return finishObject(data);
}
