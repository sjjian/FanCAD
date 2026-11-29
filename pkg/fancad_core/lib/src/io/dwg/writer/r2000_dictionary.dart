import 'dart:typed_data';

import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 DICTIONARY object (type 0x2a).
Uint8List encodeDictionary({
  required int handle,
  required int owner,
  required int reactor,
  required Map<String, int> items,
  int cloning = 1,
  int isHardOwner = 0,
  int reactorCount = 1,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, 0x2a);
  data.h(handle);
  data.bs(0); // EED
  data.bl(reactorCount); // reactors

  data.bl(items.length);
  data.bs(cloning);
  data.rc(isHardOwner);
  for (final name in items.keys) {
    writeTv(data, name);
  }
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  if (reactorCount > 0) data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  for (final value in items.values) {
    data.h(value, code: 2);
  }
  return finishObject(data);
}
