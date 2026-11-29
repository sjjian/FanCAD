import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 MATERIAL object.
///
/// Materials are class objects; [type] is the class number assigned by the
/// rebuilt classes section. R2000 predates the translucence/reflectivity
/// fields, so only the base colour and texture map block is written.
Uint8List encodeMaterialObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required CadMaterialDef material,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, material.name);
  writeTv(data, material.description);
  _writeColor(data, material.ambientColor);
  _writeColor(data, material.diffuseColor);
  _writeMap(data, material.diffuseMap);
  _writeColor(data, material.specularColor);
  // The DXF writer puts gloss before the map; the DWG stream puts it after.
  _writeMap(data, material.specularMap);
  data.bd(material.specularGlossFactor);
  _writeMap(data, material.reflectionMap);
  data.bd(material.opacityPercent);
  _writeMap(data, material.opacityMap);
  _writeMap(data, material.bumpMap);
  data.bd(material.refractionIndex);
  _writeMap(data, material.refractionMap);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}

void _writeColor(DwgBitWriter data, CadMaterialColor color) {
  data.rc(color.flag & 0xff);
  data.bd(color.factor);
  if (color.flag == 1) data.bl(color.rgb & 0xffffffff);
}

void _writeMap(DwgBitWriter data, CadMaterialMap map) {
  data.bd(map.blendFactor);
  data.rc(map.projection & 0xff);
  data.rc(map.tiling & 0xff);
  data.rc(map.autoTransform & 0xff);
  for (var i = 0; i < 16; i++) {
    data.bd(
      i < map.transformMatrix.length
          ? map.transformMatrix[i]
          : CadMaterialMap.identityMatrix[i],
    );
  }
  data.rc(map.source & 0xff);
  if (map.source == 1) {
    writeTv(data, map.filename);
  } else if (map.source == 2) {
    _writeTexture(data, map.texture ?? const CadMaterialTexture());
  }
}

void _writeTexture(DwgBitWriter data, CadMaterialTexture texture) {
  data.bs(texture.mode & 0xffff);
  switch (texture.mode) {
    case 0:
    case 1:
      _writeColor(data, texture.color1);
      _writeColor(data, texture.color2);
    case 2:
      data.bs(texture.genProcType & 0xffff);
      switch (texture.genProcType) {
        case 1:
          data.b(texture.boolValue);
        case 2:
          data.bs(texture.intValue & 0xffff);
        case 3:
          data.bd(texture.realValue);
        case 4:
          writeObjectCmc(data, texture.colorValue);
        case 5:
          writeTv(data, texture.textValue);
        case 6:
          data.bs(texture.children.length & 0xffff);
          for (final child in texture.children) {
            writeTv(data, child.name);
            _writeTexture(data, child);
          }
          data.b(texture.tableEnd);
      }
  }
}
