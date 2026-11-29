import 'dart:typed_data';

import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 IMAGEDEF_REACTOR object.
///
/// The reactor links an IMAGE entity to its IMAGEDEF. [owner] is the image
/// entity handle, matching the reference encoder's ownership direction.
Uint8List encodeImageDefReactorObject({
  required int type,
  required int handle,
  required int owner,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(0); // reactors
  data.bl(0); // class version
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
