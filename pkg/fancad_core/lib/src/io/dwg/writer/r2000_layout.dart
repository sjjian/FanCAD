import 'dart:typed_data';

import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 LAYOUT object (class type 502).
///
/// R2000 stores plot settings and the paper rectangle on the layout itself.
/// The block header is the hard owner of the entities; the ACAD_LAYOUT
/// dictionary is the soft owner (and reactor) of this object.
Uint8List encodeLayoutObject({
  required int handle,
  required int owner,
  required int reactor,
  required int blockHeader,
  required String name,
  int tabOrder = 0,
  double paperWidth = 297,
  double paperHeight = 210,
  int plotRotationMode = 0,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, 502);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, ''); // printer configuration file
  writeTv(data, ''); // paper size
  data.bs(0); // plot flags
  for (var i = 0; i < 4; i++) {
    data.bd(0); // margins
  }
  data.bd(paperWidth);
  data.bd(paperHeight);
  writeTv(data, ''); // canonical media name
  data.bd(0); // plot origin x
  data.bd(0); // plot origin y
  data.bs(0); // plot paper unit
  data.bs(plotRotationMode.clamp(0, 3));
  data.bs(0); // plot type
  data.bd(0); // plot window lower-left x
  data.bd(0); // plot window lower-left y
  data.bd(0); // plot window upper-right x
  data.bd(0); // plot window upper-right y
  writeTv(data, ''); // plot view name
  data.bd(0); // paper units
  data.bd(0); // drawing units
  writeTv(data, ''); // stylesheet
  data.bs(0); // standard scale type
  data.bd(0); // standard scale factor
  data.bd(0); // paper image origin x
  data.bd(0); // paper image origin y

  writeTv(data, name);
  data.bs(tabOrder);
  data.bs(1); // layout flags

  data.bd(0);
  data.bd(0);
  data.bd(0); // INSBASE
  data.rd(0);
  data.rd(0); // LIMMIN
  data.rd(paperWidth);
  data.rd(paperHeight); // LIMMAX
  data.bd(0);
  data.bd(0);
  data.bd(0); // UCSORG
  data.bd(1);
  data.bd(0);
  data.bd(0); // UCSXDIR
  data.bd(0);
  data.bd(1);
  data.bd(0); // UCSYDIR
  data.bd(0); // UCS elevation
  data.bs(0); // UCSORTHOVIEW
  data.bd(1e20);
  data.bd(1e20);
  data.bd(1e20); // EXTMIN
  data.bd(-1e20);
  data.bd(-1e20);
  data.bd(-1e20); // EXTMAX
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  data.h(blockHeader, code: 4);
  data.h(0, code: 4); // active viewport
  data.h(0, code: 5); // base UCS
  data.h(0, code: 5); // named UCS
  return finishObject(data);
}
