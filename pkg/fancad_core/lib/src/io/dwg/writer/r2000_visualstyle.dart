import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 VISUALSTYLE object.
///
/// The visual style is a class object; [type] is the class number assigned by
/// the rebuilt classes section. R2000 uses the pre-2010 field layout, which
/// has no per-field override bytes and no 2007 brightness double.
Uint8List encodeVisualStyleObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadVisualStyle style,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, style.description);
  data.bl(style.styleType);
  data.bl(style.faceLightingModel);
  data.bl(style.faceLightingQuality);
  data.bl(style.faceColorMode);
  data.bd(style.faceOpacity);
  data.bd(style.faceSpecular);
  writeObjectCmc(data, style.faceMonoColor);
  data.bl(style.faceModifier);
  data.bl(style.edgeModel);
  data.bl(style.edgeStyle);
  writeObjectCmc(data, style.edgeIntersectionColor);
  writeObjectCmc(data, style.edgeObscuredColor);
  data.bl(style.edgeObscuredLineType & 0xffffffff);
  data.bd(style.edgeCreaseAngle);
  data.bl(style.edgeModifier);
  writeObjectCmc(data, style.edgeColor);
  data.bd(style.edgeOpacity);
  data.bs(style.edgeWidth & 0xffff);
  data.bs(style.edgeOverhang & 0xffff);
  data.bl(style.edgeJitter);
  writeObjectCmc(data, style.edgeSilhouetteColor);
  data.bs(style.edgeSilhouetteWidth & 0xffff);
  data.rc(style.edgeHaloGap & 0xff);
  data.bs(style.edgeIsolines & 0xffff);
  data.b(style.edgeDoHidePrecision);
  data.bs(style.edgeStyleApply & 0xffff);
  data.bs(style.edgeIntersectionLineType & 0xffff);
  data.bl(style.displaySettings);
  data.bl(style.displayBrightness & 0xffffffff);
  data.bl(style.displayShadowType);
  data.b(style.internalOnly);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
