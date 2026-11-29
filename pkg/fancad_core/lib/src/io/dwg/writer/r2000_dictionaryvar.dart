import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 DICTIONARYVAR object.
///
/// The object itself carries a discriminator byte and a string. Its name lives
/// in the parent AcDbVariableDictionary entry.
Uint8List encodeDictionaryVarObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadDictionaryVar variable,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  data.rc(variable.schema);
  writeTv(data, variable.value);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
