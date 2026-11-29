import 'dart:typed_data';

import '../../../model/style.dart';
import 'bit_writer.dart';
import 'r2000_object.dart';

/// Encodes an R2000 PLOTSETTINGS object.
///
/// PLOTSETTINGS is a class object; [type] is whichever class number the
/// classes section assigned to it. R2000 stores the `AcDbPlotSettings` half of
/// a layout without the paper rectangle or viewport list, and names the object
/// only through its ACAD_PLOTSETTINGS dictionary key.
Uint8List encodePlotSettingsObject({
  required int type,
  required int handle,
  required int owner,
  required int reactor,
  required PlotSettingsDef settings,
}) {
  final data = DwgBitWriter();
  final bitsizePos = beginObject(data, type);
  data.h(handle);
  data.bs(0); // EED
  data.bl(1); // reactors

  writeTv(data, settings.printerCfgFile);
  writeTv(data, settings.paperSize);
  data.bs(settings.plotFlags & 0xffff);
  data.bd(settings.leftMargin);
  data.bd(settings.bottomMargin);
  data.bd(settings.rightMargin);
  data.bd(settings.topMargin);
  data.bd(settings.paperWidth);
  data.bd(settings.paperHeight);
  writeTv(data, settings.canonicalMediaName);
  data.bd(settings.plotOriginX);
  data.bd(settings.plotOriginY);
  data.bs(settings.plotPaperUnit & 0xffff);
  data.bs(settings.plotRotationMode & 0xffff);
  data.bs(settings.plotType & 0xffff);
  data.bd(settings.plotWindowLowerLeftX);
  data.bd(settings.plotWindowLowerLeftY);
  data.bd(settings.plotWindowUpperRightX);
  data.bd(settings.plotWindowUpperRightY);
  // R2000 keeps the named view as text; R2004 moved it to the handle stream.
  writeTv(data, settings.plotViewName);
  data.bd(settings.paperUnits);
  data.bd(settings.drawingUnits);
  writeTv(data, settings.stylesheet);
  data.bs(settings.stdScaleType & 0xffff);
  data.bd(settings.stdScaleFactor);
  data.bd(settings.paperImageOriginX);
  data.bd(settings.paperImageOriginY);
  endObjectData(data, bitsizePos);

  data.h(owner, code: 4);
  data.h(reactor, code: 4);
  data.h(0, code: 3); // xdic
  return finishObject(data);
}
