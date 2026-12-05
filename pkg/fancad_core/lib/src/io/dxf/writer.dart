import 'dart:convert';
import 'dart:math' as math;

import '../../model/document/drawing_data.dart';
import '../../model/document/layout.dart';
import '../../model/entity/entity.dart';
import '../../model/style.dart';
import '../file_write.dart';
import '../region_sat_writer.dart';

/// Header variables that DXF stores as integers (group 70).
const _headerIntVars = <String>{
  'PDMODE',
  'LUNITS',
  'LUPREC',
  'AUNITS',
  'AUPREC',
  'LIMCHECK',
  'GRIDMODE',
  'SNAPMODE',
  'ORTHOMODE',
  'FILLMODE',
  'QTEXTMODE',
  'MIRRTEXT',
  'ATTMODE',
  'MEASUREMENT',
  'TILEMODE',
  'PLIMCHECK',
  'VISRETAIN',
  'DISPSILH',
  'ISOLINES',
  'REGENMODE',
  'BLIPMODE',
};

/// Header variables that DXF stores as doubles (group 40).
const _headerRealVars = <String>{
  'LTSCALE',
  'PDSIZE',
  'CELTSCALE',
  'TEXTSIZE',
  'TRACEWID',
  'FILLETRAD',
  'CHAMFERA',
  'CHAMFERB',
  'CHAMFERC',
  'CHAMFERD',
  'THICKNESS',
  'ELEVATION',
  'DIMSCALE',
  'DIMASZ',
  'DIMEXO',
  'DIMDLI',
  'DIMEXE',
  'DIMRND',
  'DIMDLE',
  'DIMTP',
  'DIMTM',
  'DIMTXT',
  'DIMCEN',
  'DIMTSZ',
  'DIMALTF',
  'DIMLFAC',
  'DIMTVP',
  'DIMTFAC',
  'DIMGAP',
  'DIMALTRND',
};

/// Named header strings (group 1, or 3 for the codepage).
const _headerStringVars = <String>{
  'DWGCODEPAGE',
  'MENU',
  'PROJECTNAME',
  'HYPERLINKBASE',
  'STYLESHEET',
};

/// Writes a drawing as ASCII DXF.
///
/// R2000 is the default for callers that need the old container. The writer
/// writes UTF-8 bytes, so the default is R2007 (AC1021): DXF 2007 was the
/// first version whose specification defines UTF-8, and declaring R2000 while
/// writing UTF-8 makes CJK strings unreadable in other CAD applications.
/// A save that cannot produce DWG still produces a file AutoCAD, LibreCAD and
/// every other tool in the ecosystem can open, which is the difference between
/// "FanCAD drawings are trapped" and "FanCAD drawings travel".
class DxfWriter {
  const DxfWriter();

  String writeString(DrawingData document, {String acadVer = 'AC1021'}) {
    final out = StringBuffer();
    void pair(int code, Object value) {
      out.writeln(code);
      out.writeln(value);
    }

    pair(0, 'SECTION');
    pair(2, 'HEADER');
    pair(9, r'$ACADVER');
    pair(1, acadVer);
    pair(9, r'$INSUNITS');
    pair(70, int.tryParse(document.headerVariables[r'$INSUNITS'] ?? '0') ?? 0);
    pair(9, r'$CLAYER');
    pair(8, document.currentLayer);
    pair(9, r'$DIMSTYLE');
    pair(2, document.currentDimStyle);
    pair(9, r'$TEXTSTYLE');
    pair(7, document.currentTextStyle);
    for (final name in _headerIntVars) {
      final value = document.headerVariables['\$$name'];
      final number = double.tryParse(value ?? '');
      if (number == null || !number.isFinite) continue;
      pair(9, '\$$name');
      pair(70, number.round());
    }
    for (final name in _headerRealVars) {
      final value = document.headerVariables['\$$name'];
      final number = double.tryParse(value ?? '');
      if (number == null || !number.isFinite) continue;
      pair(9, '\$$name');
      pair(40, number);
    }
    for (final name in _headerStringVars) {
      final value = document.headerVariables['\$$name'];
      if (value == null || value.isEmpty) continue;
      pair(9, '\$$name');
      pair(name == 'DWGCODEPAGE' ? 3 : 1, value);
    }
    pair(0, 'ENDSEC');

    // the reference decoder 0.14 wires LAYOUT through DXF 330, not the block name.
    // Handles stay in this file only; the Dart document does not store them.
    final blockHandles = <String, String>{};
    var nextHandle = 0x40;
    String handleOf(String name) => blockHandles.putIfAbsent(
      name,
      () => (nextHandle++).toRadixString(16).toUpperCase(),
    );
    for (final block in document.blocks.values) {
      handleOf(block.name);
    }
    for (final layout in document.layouts) {
      handleOf(layout.blockName);
    }

    pair(0, 'SECTION');
    pair(2, 'TABLES');
    _lineTypes(pair, document);
    _layers(pair, document);
    _textStyles(pair, document);
    _dimStyles(pair, document);
    _blockRecords(pair, blockHandles);
    pair(0, 'ENDSEC');

    pair(0, 'SECTION');
    pair(2, 'BLOCKS');
    for (final block in document.blocks.values) {
      pair(0, 'BLOCK');
      pair(330, handleOf(block.name));
      pair(2, block.name);
      var flags = 0;
      if (block.isAnonymous) flags |= 1;
      if (block.isXref) flags |= 4;
      pair(70, flags);
      pair(10, block.basePoint.x);
      pair(20, block.basePoint.y);
      pair(30, 0);
      if (block.xrefPath.isNotEmpty) pair(1, block.xrefPath);
      if (block.description.isNotEmpty) pair(4, block.description);
      // Model-space entities live in ENTITIES. Paper-space entities and
      // viewports stay in their layout block so a reader that walks both
      // sections does not double the model.
      if (block.name != document.modelSpaceBlockName) {
        for (final entity in document.entitiesOf(block.name)) {
          _entity(pair, entity, document, paperSpace: block.isLayoutBlock);
        }
        if (block.isLayoutBlock) {
          _viewports(pair, document, block.name);
        }
      }
      pair(0, 'ENDBLK');
    }
    pair(0, 'ENDSEC');

    pair(0, 'SECTION');
    pair(2, 'ENTITIES');
    // Block order is draw order: a SORTENTSTABLE folded into the entity list
    // at import stays effective without re-emitting the table.
    for (final entity in document.entitiesOf(document.modelSpaceBlockName)) {
      _entity(pair, entity, document);
    }
    pair(0, 'ENDSEC');

    pair(0, 'SECTION');
    pair(2, 'OBJECTS');
    for (final layout in document.layouts) {
      pair(0, 'LAYOUT');
      pair(100, 'AcDbPlotSettings');
      pair(44, layout.paperWidth);
      pair(45, layout.paperHeight);
      if (layout.plotRotation != 0) {
        pair(75, Layout.normalizePlotRotation(layout.plotRotation) ~/ 90);
      }
      if (layout.plotWindow case final box?) {
        pair(72, 4);
        pair(48, box.minX);
        pair(49, box.minY);
        pair(140, box.maxX);
        pair(141, box.maxY);
      }
      if (layout.hasCustomPlotPlacement) {
        pair(142, layout.plotScale);
        pair(46, layout.plotOffsetX);
        pair(47, layout.plotOffsetY);
        if (layout.plotFit) pair(290, 1);
      }
      pair(100, 'AcDbLayout');
      pair(1, layout.name);
      // Group 2 on LAYOUT is paper_size. The associated block is 330.
      // the reference decoder 0.14 treats a block name in group 2 as invalid DXF.
      // 0.14 stores the first 330 as ownerhandle and a second as block_header.
      pair(330, handleOf(layout.blockName));
      pair(330, handleOf(layout.blockName));
      pair(71, layout.tabOrder);
    }
    pair(0, 'ENDSEC');
    pair(0, 'EOF');
    return out.toString();
  }

  Future<void> writeFile(String path, DrawingData document) async {
    await writeBytesAtomically(path, utf8.encode(writeString(document)));
  }

  void _lineTypes(void Function(int, Object) pair, DrawingData document) {
    pair(0, 'TABLE');
    pair(2, 'LTYPE');
    pair(70, document.lineTypes.length);
    for (final lineType in document.lineTypes.values) {
      pair(0, 'LTYPE');
      pair(2, lineType.name);
      pair(70, 0);
      if (lineType.description.isNotEmpty) pair(3, lineType.description);
      pair(72, 65);
      pair(73, lineType.pattern.length);
      final length = lineType.patternLength > 0
          ? lineType.patternLength
          : lineType.pattern.fold<double>(0, (sum, dash) => sum + dash.abs());
      pair(40, length);
      for (final dash in lineType.pattern) {
        pair(49, dash);
      }
    }
    pair(0, 'ENDTAB');
  }

  void _layers(void Function(int, Object) pair, DrawingData document) {
    pair(0, 'TABLE');
    pair(2, 'LAYER');
    pair(70, document.layers.length);
    for (final layer in document.layers.values) {
      pair(0, 'LAYER');
      pair(2, layer.name);
      pair(70, (layer.frozen ? 1 : 0) | (layer.locked ? 4 : 0));
      final aci = _aci(layer.color);
      // A negative colour is how DXF records an off layer. Writing the
      // unsigned index would turn every hidden layer back on at the next open.
      final index = aci.abs() == 0 ? 7 : aci.abs();
      pair(62, layer.visible ? aci : -index);
      if (layer.color.kind == ColorKind.trueColor) {
        pair(420, layer.color.value);
      }
      pair(6, layer.lineType);
      if (layer.lineWeight != LineWeight.byDefault) {
        pair(370, layer.lineWeight);
      }
      if (!layer.plottable) pair(290, 0);
      if (layer.transparency > 0) {
        final alpha = ((1 - layer.transparency / 100) * 255).round().clamp(
          0,
          255,
        );
        pair(440, 0x02000000 | alpha);
      }
    }
    pair(0, 'ENDTAB');
  }

  void _textStyles(void Function(int, Object) pair, DrawingData document) {
    pair(0, 'TABLE');
    pair(2, 'STYLE');
    pair(70, document.textStyles.length);
    for (final style in document.textStyles.values) {
      pair(0, 'STYLE');
      pair(2, style.name);
      pair(70, 0);
      pair(40, style.height);
      pair(41, style.widthFactor == 0 ? 1 : style.widthFactor);
      if (style.obliqueAngle != 0) {
        pair(50, style.obliqueAngle * 180 / math.pi);
      }
      var generation = 0;
      if (style.backwards) generation |= 2;
      if (style.upsideDown) generation |= 4;
      if (generation != 0) pair(71, generation);
      pair(3, style.fontFamily);
      if (style.bigFontFamily.isNotEmpty) pair(4, style.bigFontFamily);
    }
    pair(0, 'ENDTAB');
  }

  void _blockRecords(
    void Function(int, Object) pair,
    Map<String, String> blockHandles,
  ) {
    pair(0, 'TABLE');
    pair(2, 'BLOCK_RECORD');
    pair(70, blockHandles.length);
    for (final entry in blockHandles.entries) {
      pair(0, 'BLOCK_RECORD');
      pair(5, entry.value);
      pair(2, entry.key);
    }
    pair(0, 'ENDTAB');
  }

  void _dimStyles(void Function(int, Object) pair, DrawingData document) {
    pair(0, 'TABLE');
    pair(2, 'DIMSTYLE');
    pair(70, document.dimStyles.length);
    for (final style in document.dimStyles.values) {
      pair(0, 'DIMSTYLE');
      pair(100, 'AcDbSymbolTableRecord');
      pair(100, 'AcDbDimStyleTableRecord');
      pair(2, style.name);
      pair(70, 0);
      pair(140, style.textHeight);
      pair(41, style.arrowSize);
      pair(42, style.extensionLineOffset);
      pair(44, style.extensionLineExtend);
      pair(46, style.textGap);
      pair(40, style.scale);
      pair(271, style.decimalPlaces);
      pair(7, style.textStyle);
    }
    pair(0, 'ENDTAB');
  }

  void _viewports(
    void Function(int, Object) pair,
    DrawingData document,
    String blockName,
  ) {
    var id = 2;
    for (final layout in document.layouts) {
      if (layout.blockName != blockName) continue;
      for (final viewport in layout.viewports) {
        pair(0, 'VIEWPORT');
        pair(8, viewport.layer);
        pair(10, viewport.paperBounds.center.x);
        pair(20, viewport.paperBounds.center.y);
        pair(30, 0);
        pair(40, viewport.paperBounds.width);
        pair(41, viewport.paperBounds.height);
        pair(68, viewport.isOn ? 1 : 0);
        pair(69, id++);
        pair(12, viewport.modelCenter.x);
        pair(22, viewport.modelCenter.y);
        final scale = viewport.scale;
        pair(
          45,
          scale == 0
              ? viewport.paperBounds.height
              : viewport.paperBounds.height / scale,
        );
        if (viewport.rotation != 0) {
          pair(50, viewport.rotation * 180 / math.pi);
        }
        var flags = 0;
        if (viewport.locked) flags |= 16384;
        if (!viewport.isOn) flags |= 131072;
        if (flags != 0) pair(90, flags);
        for (final name in viewport.frozenLayers) {
          pair(331, name);
        }
      }
    }
  }

  void _entity(
    void Function(int, Object) pair,
    CadEntity entity,
    DrawingData document, {
    bool paperSpace = false,
  }) {
    switch (entity) {
      case LineEntity(:final start, :final end):
        pair(0, 'LINE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, start.x);
        pair(20, start.y);
        pair(11, end.x);
        pair(21, end.y);
      case CircleEntity(:final center, :final radius):
        pair(0, 'CIRCLE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, center.x);
        pair(20, center.y);
        pair(40, radius);
      case ArcEntity(
        :final center,
        :final radius,
        :final startAngle,
        :final endAngle,
      ):
        pair(0, 'ARC');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, center.x);
        pair(20, center.y);
        pair(40, radius);
        pair(50, startAngle * 180 / math.pi);
        pair(51, endAngle * 180 / math.pi);
      case WipeoutEntity():
        // ASCII DXF has no lightweight WIPEOUT without IMAGEDEF plumbing.
        // Keep the visible mask boundary as a closed polyline.
        pair(0, 'LWPOLYLINE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(90, entity.vertexCount);
        pair(70, 1);
        for (var i = 0; i < entity.vertexCount; i++) {
          final p = entity.vertexAt(i);
          pair(10, p.x);
          pair(20, p.y);
        }
      case PolylineEntity():
        pair(0, 'LWPOLYLINE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(90, entity.vertexCount);
        pair(70, entity.closed ? 1 : 0);
        if (entity.constantWidth != 0) pair(43, entity.constantWidth);
        for (var i = 0; i < entity.vertexCount; i++) {
          final p = entity.vertexAt(i);
          pair(10, p.x);
          pair(20, p.y);
          final bulge = entity.bulgeAt(i);
          if (bulge != 0) pair(42, bulge);
        }
      case PointEntity(:final position):
        pair(0, 'POINT');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, position.x);
        pair(20, position.y);
      case TextEntity():
        pair(0, 'TEXT');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.position.x);
        pair(20, entity.position.y);
        pair(40, entity.height);
        pair(1, entity.content);
        if (entity.rotation != 0) {
          pair(50, entity.rotation * 180 / math.pi);
        }
        pair(7, entity.styleName);
      case MTextEntity():
        pair(0, 'MTEXT');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.position.x);
        pair(20, entity.position.y);
        pair(40, entity.height);
        pair(41, entity.rectangleWidth);
        pair(1, entity.content);
        pair(71, entity.attachment);
        pair(7, entity.styleName);
      case InsertEntity():
        pair(0, entity.isArray ? 'MINSERT' : 'INSERT');
        _common(pair, entity, paperSpace: paperSpace);
        pair(2, entity.blockName);
        pair(10, entity.position.x);
        pair(20, entity.position.y);
        pair(41, entity.scale.x);
        pair(42, entity.scale.y);
        if (entity.rotation != 0) {
          pair(50, entity.rotation * 180 / math.pi);
        }
        if (entity.isArray) {
          pair(70, entity.columnCount);
          pair(71, entity.rowCount);
          pair(44, entity.columnSpacing);
          pair(45, entity.rowSpacing);
        }
        final defs = document.attdefsOf(entity.blockName);
        if (defs.isNotEmpty || entity.attributes.isNotEmpty) {
          pair(66, 1);
          for (final def in defs) {
            _attribPairs(
              pair,
              def
                  .toAttrib(entity.attributeValue(def.tag, def.defaultValue))
                  .transformed(entity.transformFor(0, 0)),
              paperSpace: paperSpace,
            );
          }
          pair(0, 'SEQEND');
        }
      case EllipseEntity():
        pair(0, 'ELLIPSE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.center.x);
        pair(20, entity.center.y);
        pair(11, entity.majorAxis.x);
        pair(21, entity.majorAxis.y);
        pair(40, entity.ratio);
        pair(41, entity.startParam);
        pair(42, entity.endParam);
      case HatchEntity():
        pair(0, 'HATCH');
        _common(pair, entity, paperSpace: paperSpace);
        pair(2, entity.patternName);
        pair(70, entity.solid ? 1 : 0);
        pair(41, entity.patternScale);
        if (entity.patternAngle != 0) {
          pair(52, entity.patternAngle * 180 / math.pi);
        }
        pair(91, entity.loops.length);
        for (final loop in entity.loops) {
          pair(92, loop.isOuter ? 1 : 0);
          pair(93, loop.pointCount);
          for (var i = 0; i < loop.pointCount; i++) {
            pair(10, loop.vertices[i * 2]);
            pair(20, loop.vertices[i * 2 + 1]);
          }
        }
        if (entity.patternLines.isNotEmpty) {
          pair(78, entity.patternLines.length);
          for (final line in entity.patternLines) {
            pair(53, line.angle * 180 / math.pi);
            pair(43, line.originX);
            pair(44, line.originY);
            pair(45, line.deltaX);
            pair(46, line.deltaY);
            pair(79, line.dashes.length);
            for (final dash in line.dashes) {
              pair(49, dash);
            }
          }
        }
      case DimensionEntity():
        pair(0, 'DIMENSION');
        _common(pair, entity, paperSpace: paperSpace);
        if (entity.blockName.isNotEmpty) pair(2, entity.blockName);
        pair(3, entity.styleName);
        pair(70, entity.dimensionType);
        pair(1, entity.overrideText);
        pair(42, entity.measurement);
        pair(11, entity.textPosition.x);
        pair(21, entity.textPosition.y);
        final points = entity.definitionPoints;
        void point(int index, int code) {
          if (index >= points.length) return;
          pair(code, points[index].x);
          pair(code + 10, points[index].y);
        }

        switch (entity.dimensionType & 0x0F) {
          case 2:
            // xline1 start/end, xline2 start, arc definition point.
            point(0, 13);
            point(1, 14);
            point(2, 15);
            point(3, 10);
          case 5:
            if (points.length >= 4) {
              // DWG order: arc point, xline1, xline2, angle vertex.
              point(0, 10);
              point(1, 13);
              point(2, 14);
              point(3, 15);
            } else {
              // Legacy model order: xline1, xline2, angle vertex.
              point(0, 13);
              point(1, 14);
              point(2, 15);
            }
          case 3 || 4:
            // Definition point on the circle and its centre.
            point(1, 10);
            point(0, 15);
          default:
            // Linear, aligned and ordinate: first origin, second origin,
            // dimension line definition point.
            point(0, 13);
            point(1, 14);
            point(2, 10);
        }
      case SolidEntity(:final corners):
        pair(0, 'SOLID');
        _common(pair, entity, paperSpace: paperSpace);
        for (var i = 0; i < 4; i++) {
          final p = i < corners.length ? corners[i] : corners.last;
          pair(10 + i, p.x);
          pair(20 + i, p.y);
        }
      case RayEntity(:final origin, :final direction):
        pair(0, 'RAY');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, origin.x);
        pair(20, origin.y);
        pair(11, direction.x);
        pair(21, direction.y);
      case XLineEntity(:final origin, :final direction):
        pair(0, 'XLINE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, origin.x);
        pair(20, origin.y);
        pair(11, direction.x);
        pair(21, direction.y);
      case SplineEntity():
        pair(0, 'SPLINE');
        _common(pair, entity, paperSpace: paperSpace);
        var flags = 8; // planar
        if (entity.closed) flags |= 1;
        if (entity.weights.isNotEmpty) flags |= 4;
        pair(70, flags);
        pair(71, entity.degree);
        pair(72, entity.knots.length);
        pair(73, entity.controlPointCount);
        final fit = entity.fitPoints;
        if (fit != null && fit.length >= 2) {
          pair(74, fit.length ~/ 2);
        }
        for (final knot in entity.knots) {
          pair(40, knot);
        }
        for (var i = 0; i < entity.controlPointCount; i++) {
          pair(10, entity.controlPoints[i * 2]);
          pair(20, entity.controlPoints[i * 2 + 1]);
          pair(30, 0);
          if (i < entity.weights.length) pair(41, entity.weights[i]);
        }
        if (fit != null) {
          for (var i = 0; i < fit.length ~/ 2; i++) {
            pair(11, fit[i * 2]);
            pair(21, fit[i * 2 + 1]);
            pair(31, 0);
          }
        }
      case LeaderEntity():
        pair(0, 'LEADER');
        _common(pair, entity, paperSpace: paperSpace);
        pair(3, entity.styleName);
        pair(71, entity.hasArrowHead ? 1 : 0);
        pair(76, entity.vertices.length ~/ 2);
        for (var i = 0; i < entity.vertices.length ~/ 2; i++) {
          pair(10, entity.vertices[i * 2]);
          pair(20, entity.vertices[i * 2 + 1]);
          pair(30, 0);
        }
      case MLeaderEntity():
        pair(0, 'MULTILEADER');
        _common(pair, entity, paperSpace: paperSpace);
        pair(3, entity.styleName);
        pair(1, entity.content);
        pair(40, entity.textHeight);
        if (entity.textRotation != 0) {
          pair(50, entity.textRotation * 180 / math.pi);
        }
        pair(71, entity.hasArrowHead ? 1 : 0);
        pair(11, entity.textPosition.x);
        pair(21, entity.textPosition.y);
        pair(31, 0);
        for (var i = 0; i < entity.vertices.length ~/ 2; i++) {
          pair(10, entity.vertices[i * 2]);
          pair(20, entity.vertices[i * 2 + 1]);
          pair(30, 0);
        }
      case AttdefEntity():
        pair(0, 'ATTDEF');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.position.x);
        pair(20, entity.position.y);
        pair(40, entity.height);
        pair(1, entity.defaultValue);
        pair(2, entity.tag);
        pair(3, entity.prompt);
        pair(70, entity.flags);
        if (entity.rotation != 0) {
          pair(50, entity.rotation * 180 / math.pi);
        }
        pair(7, entity.styleName);
      case AttribEntity():
        _attribPairs(pair, entity, paperSpace: paperSpace);
      case ImageEntity():
        pair(0, 'IMAGE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.origin.x);
        pair(20, entity.origin.y);
        pair(30, 0);
        pair(11, entity.uVector.x);
        pair(21, entity.uVector.y);
        pair(31, 0);
        pair(12, entity.vVector.x);
        pair(22, entity.vVector.y);
        pair(32, 0);
        pair(1, entity.reference);
      case RegionEntity():
        final source = entity.source;
        final sourceSat =
            source != null &&
                source.format == 'sat' &&
                (source.transform == null || source.transform!.isIdentity)
            ? source.text
            : '';
        final result = sourceSat.isNotEmpty
            ? RegionSatWriteResult(sourceSat, approximated: entity.approximated)
            : const RegionSatWriter().writeResult(entity.geometry);
        final sat = result.text;
        if (sat == null || sat.isEmpty) {
          // Keep the outline visible when ACIS cannot be generated.
          for (final component in entity.components) {
            for (final loop in [component.outer, ...component.holes]) {
              final points = loop.toBuffer(0.01);
              if (points.length < 4) continue;
              pair(0, 'LWPOLYLINE');
              _common(pair, entity, paperSpace: paperSpace);
              pair(90, points.length ~/ 2);
              pair(70, 1);
              for (var i = 0; i < points.length ~/ 2; i++) {
                pair(10, points[i * 2]);
                pair(20, points[i * 2 + 1]);
              }
            }
          }
          break;
        }
        pair(0, 'REGION');
        _common(pair, entity, paperSpace: paperSpace);
        if (result.approximated) pair(999, 'FanCAD REGION APPROXIMATED');
        pair(100, 'AcDbModelerGeometry');
        pair(70, 1);
        final lines = sat.split('\n');
        var first = true;
        for (final line in lines) {
          if (line.isEmpty) continue;
          pair(first ? 1 : 3, line);
          first = false;
        }
      case ShapeEntity():
        pair(0, 'SHAPE');
        _common(pair, entity, paperSpace: paperSpace);
        pair(10, entity.position.x);
        pair(20, entity.position.y);
        pair(40, entity.size);
        // DXF names the shape; the number is the only identity a DWG carries.
        pair(2, entity.shapeNumber.toString());
        if (entity.rotation != 0) {
          pair(50, entity.rotation * 180 / math.pi);
        }
        if (entity.widthFactor != 1) pair(41, entity.widthFactor);
        if (entity.obliqueAngle != 0) {
          pair(51, entity.obliqueAngle * 180 / math.pi);
        }
        pair(7, entity.styleName);
      case UnknownEntity():
        // ASCII DXF cannot carry the original DWG payload. A POINT at the
        // origin would move every unsupported object onto 0,0.
        break;
    }
  }

  void _attribPairs(
    void Function(int, Object) pair,
    AttribEntity entity, {
    required bool paperSpace,
  }) {
    pair(0, 'ATTRIB');
    _common(pair, entity, paperSpace: paperSpace);
    pair(10, entity.position.x);
    pair(20, entity.position.y);
    pair(40, entity.height);
    pair(1, entity.value);
    pair(2, entity.tag);
    pair(70, entity.invisible ? 1 : 0);
    if (entity.rotation != 0) {
      pair(50, entity.rotation * 180 / math.pi);
    }
    pair(7, entity.styleName);
  }

  void _common(
    void Function(int, Object) pair,
    CadEntity entity, {
    bool paperSpace = false,
  }) {
    pair(5, entity.id.toRadixString(16));
    if (paperSpace) pair(67, 1);
    pair(8, entity.props.layer);
    if (entity.props.color.kind == ColorKind.indexed) {
      pair(62, entity.props.color.value);
    } else if (entity.props.color.kind == ColorKind.trueColor) {
      pair(420, entity.props.color.value);
    }
    if (entity.props.lineType != 'ByLayer') pair(6, entity.props.lineType);
    if (entity.props.lineWeight != LineWeight.byLayer) {
      pair(370, entity.props.lineWeight);
    }
    if (entity.props.lineTypeScale != 1 && entity.props.lineTypeScale > 0) {
      pair(48, entity.props.lineTypeScale);
    }
    if (entity.props.transparency > 0) {
      final alpha = ((1 - entity.props.transparency / 100) * 255).round().clamp(
        0,
        255,
      );
      pair(440, 0x02000000 | alpha);
    }
    if (!entity.props.visible) pair(60, 1);
  }

  static int _aci(CadColor color) =>
      color.kind == ColorKind.indexed ? color.value : 7;
}
