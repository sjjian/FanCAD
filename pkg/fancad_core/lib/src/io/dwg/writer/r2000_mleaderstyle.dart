import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 MLEADERSTYLE object.
///
/// MLEADERSTYLE is a class object; [type] is the class number assigned by the
/// rebuilt classes section. R2000 predates the on-disk class-version field, so
/// the writer always uses class version 2 semantics. The object has no name;
/// its ACAD_MLEADERSTYLE dictionary key supplies it.
Uint8List encodeMLeaderStyleObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required MLeaderStyleDef style,
  required int lineTypeHandle,
  required int arrowHeadHandle,
  required int textStyleHandle,
  required int blockHandle,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  data.bs(style.contentType & 0xffff);
  data.bs(style.mleaderOrder & 0xffff);
  data.bs(style.leaderOrder & 0xffff);
  data.bl(style.maxPoints);
  data.bd(style.firstSegmentAngle);
  data.bd(style.secondSegmentAngle);
  data.bs(style.leaderType & 0xffff);
  writeObjectCmc(data, style.lineColor);
  data.bl(style.lineWeight & 0xffffffff);
  data.b(style.hasLanding);
  data.bd(style.landingGap);
  data.b(style.hasDogleg);
  data.bd(style.landingDistance);
  writeTv(data, style.description);
  data.bd(style.arrowHeadSize);
  writeTv(data, style.textDefault);
  data.bs(style.attachLeft & 0xffff);
  data.bs(style.attachRight & 0xffff);
  data.bs(style.textAngleType & 0xffff);
  data.bs(style.textAlignType & 0xffff);
  writeObjectCmc(data, style.textColor);
  data.bd(style.textHeight);
  data.b(style.hasTextFrame);
  data.b(style.textAlwaysLeft);
  data.bd(style.alignSpace);
  writeObjectCmc(data, style.blockColor);
  data.bd(style.blockScaleX);
  data.bd(style.blockScaleY);
  data.bd(style.blockScaleZ);
  data.b(style.useBlockScale);
  data.bd(style.blockRotation);
  data.b(style.useBlockRotation);
  data.bs(style.blockConnection & 0xffff);
  data.bd(style.scale);
  data.b(style.isChanged);
  data.b(style.isAnnotative);
  data.bd(style.breakSize);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  data.h(lineTypeHandle, code: 5);
  data.h(arrowHeadHandle, code: 5);
  data.h(textStyleHandle, code: 5);
  data.h(blockHandle, code: 5);
  return finishObject(data);
}
