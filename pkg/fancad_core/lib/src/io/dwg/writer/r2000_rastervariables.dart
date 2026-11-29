import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes the R2000 RASTERVARIABLES object (ACAD_IMAGE_VARS).
Uint8List encodeRasterVariablesObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadRasterVariables variables,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors
  data.bl(0); // class version
  data.bs(variables.imageFrame & 0xffff);
  data.bs(variables.imageQuality & 0xffff);
  data.bs(variables.units & 0xffff);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}

/// Encodes the R2000 WIPEOUTVARIABLES object (ACAD_WIPEOUT_VARS).
Uint8List encodeWipeoutVariablesObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadWipeoutVariables variables,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors
  data.bl(0); // class version
  data.bs(variables.displayFrame & 0xffff);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
