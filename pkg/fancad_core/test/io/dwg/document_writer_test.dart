import 'dart:typed_data';

import 'package:fancad_core/src/core.dart';
import 'package:fancad_core/src/io/dwg/aci_palette.dart';
import 'package:fancad_core/src/io/dwg/dwg_document.dart';
import 'package:fancad_core/src/io/dwg/dwg_reader.dart';
import 'package:fancad_core/src/io/dwg/writer/cad_document_writer.dart';
import 'package:fancad_core/src/io/dwg/writer/r2000_header_writer.dart';
import 'package:fancad_core/src/io/dwg/writer/r2000_writer.dart';
import 'package:fancad_core/src/io/dwg/writer/template_layout.dart';
import 'package:fancad_test/fancad_test.dart';
import 'package:test/test.dart';

void main() {
  group('CadDocument R2000 writer', () {
    test('round-trips the supported entity types', () {
      final document = drawing(
        layers: const [
          LayerDef(name: 'Walls', color: CadColor.indexed(1)),
          LayerDef(name: 'Dims', color: CadColor.indexed(2)),
        ],
        entities: [
          const LineEntity(
            id: 0,
            props: EntityProps(layer: 'Walls'),
            start: Vec2.zero(),
            end: Vec2(10, 5),
          ),
          const CircleEntity(id: 0, center: Vec2(20, 20), radius: 5),
          const ArcEntity(
            id: 0,
            center: Vec2(40, 20),
            radius: 5,
            startAngle: 0,
            endAngle: 1.5,
          ),
          const EllipseEntity(
            id: 0,
            center: Vec2(60, 20),
            majorAxis: Vec2(10, 0),
            ratio: 0.5,
          ),
          const PointEntity(id: 0, position: Vec2(1, 2)),
          const TextEntity(
            id: 0,
            props: EntityProps(layer: 'Dims'),
            position: Vec2(10, 30),
            content: 'Hello',
            height: 4,
          ),
          PolylineEntity.fromPoints(
            id: 0,
            points: const [Vec2(0, 0), Vec2(10, 0), Vec2(10, 10)],
            closed: true,
          ),
          const SolidEntity(
            id: 0,
            corners: [Vec2(0, 0), Vec2(5, 0), Vec2(5, 5), Vec2(0, 5)],
          ),
          SplineEntity(
            id: 0,
            knots: [0, 0, 0, 0, 1, 1, 1, 1],
            controlPoints: Float64List.fromList([0, 0, 10, 20, 20, 20, 30, 0]),
          ),
          const MTextEntity(id: 0, position: Vec2(10, 40), content: 'note'),
          const AttribEntity(
            id: 0,
            position: Vec2(10, 50),
            tag: 'TAG',
            value: 'Value',
          ),
          const AttdefEntity(
            id: 0,
            position: Vec2(10, 60),
            tag: 'TAG2',
            prompt: 'Prompt?',
            defaultValue: 'Default',
          ),
          const RayEntity(id: 0, origin: Vec2.zero(), direction: Vec2(1, 1)),
          const XLineEntity(id: 0, origin: Vec2(5, 5), direction: Vec2(0, 1)),
          LeaderEntity(
            id: 0,
            vertices: Float64List.fromList([0, 0, 10, 10, 20, 10]),
          ),
          const DimensionEntity(
            id: 0,
            definitionPoints: [Vec2(0, 0), Vec2(10, 0), Vec2(5, 5)],
            textPosition: Vec2(5, 6),
            measurement: 10,
            dimensionType: 0,
          ),
          HatchEntity(
            id: 0,
            loops: [
              HatchLoop(
                vertices: Float64List.fromList([0, 0, 10, 0, 10, 10, 0, 10]),
              ),
            ],
          ),
          const ImageEntity(
            id: 0,
            reference: 'logo.png',
            origin: Vec2(50, 50),
            uVector: Vec2(20, 0),
            vVector: Vec2(0, 10),
          ),
          MLeaderEntity(
            id: 0,
            vertices: Float64List.fromList([0, 0, 10, 10, 20, 10]),
            content: 'Callout',
            textPosition: const Vec2(20, 10),
          ),
          WipeoutEntity(
            id: 0,
            origin: const Vec2(100, 100),
            uVector: const Vec2(20, 0),
            vVector: const Vec2(0, 10),
            clipVertices: Float64List.fromList([0, 0, 1, 0, 1, 1, 0, 1]),
          ),
        ],
      );

      expect(canWriteR2000Document(document), isTrue);
      final bytes = writeR2000Document(document);
      final parsed = DwgReader.readBytes(bytes);
      expect(parsed.entities, hasLength(20));
      expect(
        parsed.entities.map((entity) => entity.typeName),
        containsAll([
          'LINE',
          'CIRCLE',
          'ARC',
          'ELLIPSE',
          'POINT',
          'TEXT',
          'LWPOLYLINE',
          'SOLID',
          'SPLINE',
          'MTEXT',
          'ATTRIB',
          'ATTDEF',
          'RAY',
          'XLINE',
          'LEADER',
          'DIMENSION_LINEAR',
          'HATCH',
          'IMAGE',
          'MULTILEADER',
          'WIPEOUT',
        ]),
      );

      final reopened = dwgToDocument(parsed);
      expect(reopened.entities, hasLength(20));
      expect(reopened.entities.whereType<LineEntity>().single.end, Vec2(10, 5));
      expect(reopened.entities.whereType<TextEntity>().single.content, 'Hello');
      expect(
        reopened.entities.whereType<TextEntity>().single.props.layer,
        'Dims',
      );
      expect(
        reopened.layers.values.map((layer) => layer.name),
        containsAll(['0', 'Walls', 'Dims']),
      );
      expect(
        reopened.entities.whereType<DimensionEntity>().single.measurement,
        10,
      );
      expect(reopened.entities.whereType<HatchEntity>(), hasLength(1));
      expect(
        reopened.entities.whereType<ImageEntity>().single.reference,
        'logo.png',
      );
      final mleader = reopened.entities.whereType<MLeaderEntity>().single;
      expect(mleader.content, 'Callout');
      expect(mleader.vertices, hasLength(6));
      expect(mleader.textPosition, const Vec2(20, 10));
      final wipeout = reopened.entities.whereType<WipeoutEntity>().single;
      expect(wipeout.origin, const Vec2(100, 100));
      expect(wipeout.uVector, const Vec2(20, 0));
      expect(wipeout.vVector, const Vec2(0, 10));
      expect(wipeout.clipVertices, [0, 0, 1, 0, 1, 1, 0, 1]);
    });

    test('a reordered block keeps its draw order through DWG', () {
      final document = drawing(
        entities: const [
          LineEntity(id: 0, start: Vec2(0, 0), end: Vec2(10, 0)),
          LineEntity(id: 0, start: Vec2(100, 0), end: Vec2(110, 0)),
          LineEntity(id: 0, start: Vec2(200, 0), end: Vec2(210, 0)),
        ],
      );
      final block = document.blocks[document.modelSpaceBlockName]!;
      // Draw order 3, 1, 2, the shape an imported SORTENTSTABLE leaves behind.
      final ids = block.entityIds;
      document.putBlock(block.copyWith(entityIds: [ids[2], ids[0], ids[1]]));

      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      expect(
        [
          for (final line
              in reopened
                  .entitiesOf(reopened.modelSpaceBlockName)
                  .whereType<LineEntity>())
            line.start.x,
        ],
        [200, 0, 100],
      );
    });

    test('writes a SHAPE with its shape number and style', () {
      final document = drawing(
        entities: const [
          ShapeEntity(
            id: 0,
            position: Vec2(6, 7),
            size: 2,
            rotation: 0.5,
            widthFactor: 0.8,
            obliqueAngle: 0.15,
            shapeNumber: 131,
          ),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final shape = parsed.entities.single;
      expect(shape.typeName, 'SHAPE');
      expect(shape.values[0], 6);
      expect(shape.values[1], 7);
      expect(shape.values[3], 2);
      expect(shape.values[4], 0.5);
      expect(shape.values[5], 0.8);
      expect(shape.values[6], 0.15);
      expect(shape.values[7], 131);
      final reopened = dwgToDocument(parsed);
      final mapped = reopened.entities.whereType<ShapeEntity>().single;
      expect(mapped.position, const Vec2(6, 7));
      expect(mapped.shapeNumber, 131);
      expect(mapped.rotation, 0.5);
      expect(mapped.widthFactor, 0.8);
    });

    test('writes block definitions and inserts', () {
      final document = drawing(
        blocks: const [
          BlockRecord(
            name: 'B',
            basePoint: Vec2(1, 2),
            entityIds: [],
            description: 'Bracket',
          ),
        ],
        entities: const [
          InsertEntity(
            id: 0,
            blockName: 'B',
            position: Vec2(5, 5),
            scale: Vec2(2, 2),
            rotation: 0.5,
            attributes: {'TAG': 'Custom'},
          ),
        ],
        owned: {
          'B': [
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
            const CircleEntity(id: 0, center: Vec2(5, 5), radius: 3),
            const AttdefEntity(
              id: 0,
              position: Vec2(1, 1),
              tag: 'TAG',
              defaultValue: 'Default',
            ),
          ],
        },
      );
      expect(canWriteR2000Document(document), isTrue);
      final bytes = writeR2000Document(document);
      final parsed = DwgReader.readBytes(bytes);
      expect(parsed.blocks.values.map((block) => block.name), contains('B'));
      final insert = parsed.entities.firstWhere(
        (entity) => entity.typeName == 'INSERT',
      );
      expect(insert.blockHandle, isNonZero);
      expect(parsed.blocks[insert.blockHandle]?.name, 'B');
      final blockEntities = parsed.entities.where(
        (entity) =>
            entity.ownerHandle == insert.blockHandle &&
            entity.typeName != 'ATTRIB' &&
            entity.typeName != 'SEQEND',
      );
      expect(blockEntities, hasLength(3));
      final attrib = parsed.entities.firstWhere(
        (entity) => entity.typeName == 'ATTRIB',
      );
      expect(attrib.text, 'Custom');
      expect(attrib.ownerHandle, insert.handle);

      final reopened = dwgToDocument(parsed);
      expect(reopened.blocks.keys, contains('B'));
      expect(reopened.blocks['B']!.basePoint, Vec2(1, 2));
      expect(reopened.blocks['B']!.description, 'Bracket');
      expect(reopened.entitiesOf('B'), hasLength(3));
      final reopenedInsert = reopened.entities.whereType<InsertEntity>().single;
      expect(reopenedInsert.attributes['TAG'], 'Custom');
    });

    test('writes named line types and assigns them', () {
      final document = CadDocument()
        ..putLineType(
          const LineTypeDef(
            name: 'DASHED',
            description: 'Dashed',
            pattern: [12, -6],
            patternLength: 18,
          ),
        )
        ..putLayer(const LayerDef(name: 'Dashed', lineType: 'DASHED'))
        ..addEntity(
          const LineEntity(
            id: 0,
            props: EntityProps(layer: 'Dashed', lineType: 'DASHED'),
            start: Vec2.zero(),
            end: Vec2(10, 0),
          ),
        );
      expect(canWriteR2000Document(document), isTrue);
      final bytes = writeR2000Document(document);
      final layout = R2000TemplateLayout.read(bytes);
      expect(layout.lineTypes.keys, contains('DASHED'));
      final parsed = DwgReader.readBytes(bytes);
      expect(parsed.entities, hasLength(1));
      expect(parsed.entities.single.text, isEmpty);
    });

    test('writes named text styles', () {
      final document = CadDocument()
        ..putTextStyle(
          const TextStyleDef(
            name: 'RomanS',
            fontFamily: 'romans',
            widthFactor: 0.8,
          ),
        )
        ..addEntity(
          const TextEntity(
            id: 0,
            position: Vec2.zero(),
            content: 'Hello',
            styleName: 'RomanS',
          ),
        );
      expect(canWriteR2000Document(document), isTrue);
      final layout = R2000TemplateLayout.read(writeR2000Document(document));
      expect(layout.textStyles.keys, contains('ROMANS'));
      expect(layout.textStyles.keys, contains('STANDARD'));
    });

    test('writes paper-space entities', () {
      final document =
          drawing(
              entities: const [
                LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
              ],
            )
            ..putBlock(
              const BlockRecord(name: '*Paper_Space0', isLayoutBlock: true),
            )
            ..addLayout(const Layout(name: 'Sheet', blockName: '*Paper_Space0'))
            ..addEntity(
              const TextEntity(id: 0, position: Vec2(10, 10), content: 'Paper'),
              blockName: '*Paper_Space0',
            );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final paperBlock = parsed.blocks.values.firstWhere(
        (block) => block.name.toUpperCase().startsWith('*PAPER_SPACE'),
      );
      final paper = parsed.entities
          .where((entity) => entity.ownerHandle == paperBlock.handle)
          .single;
      expect(paper.entmode, 0);
      expect(
        parsed.entities.where((entity) => entity.entmode == 2),
        hasLength(1),
      );
    });

    test('round-trips a MINSERT block array', () {
      final document = drawing(
        blocks: const [BlockRecord(name: 'COLUMN')],
        owned: {
          'COLUMN': [
            const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 1)),
          ],
        },
        entities: const [
          InsertEntity(
            id: 0,
            blockName: 'COLUMN',
            position: Vec2(5, 5),
            columnCount: 3,
            rowCount: 2,
            columnSpacing: 10,
            rowSpacing: 20,
          ),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      final insert = reopened.entities.whereType<InsertEntity>().single;
      expect(insert.columnCount, 3);
      expect(insert.rowCount, 2);
      expect(insert.columnSpacing, 10);
      expect(insert.rowSpacing, 20);
    });

    test('round-trips a Unicode text style name and font', () {
      final document = drawing(
        textStyles: const [TextStyleDef(name: '标题', fontFamily: '宋体.ttf')],
        entities: const [
          TextEntity(
            id: 0,
            position: Vec2.zero(),
            content: 'Title',
            styleName: '标题',
          ),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      expect(
        (reopened.entities.whereType<TextEntity>().single).styleName,
        '标题',
      );
      expect(reopened.textStyles['标题']?.fontFamily, '宋体.ttf');
    });

    test('preserves entity linetype scale, weight and colour', () {
      final document = drawing(
        entities: const [
          LineEntity(
            id: 0,
            props: EntityProps(
              lineTypeScale: 2.5,
              lineWeight: 50,
              color: CadColor.indexed(3),
            ),
            start: Vec2.zero(),
            end: Vec2(10, 0),
          ),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final line = DwgReader.readBytes(
        writeR2000Document(document),
      ).entities.single;
      expect(line.lineTypeScale, closeTo(2.5, 1e-12));
      expect(line.lineWeight, 50);
      expect(line.colorIndex, 3);
    });

    test('approximates a true colour with an ACI on R2000', () {
      final document = drawing(
        entities: const [
          LineEntity(
            id: 0,
            props: EntityProps(color: CadColor.rgb(0x123456)),
            start: Vec2.zero(),
            end: Vec2(10, 0),
          ),
        ],
      );
      final line = DwgReader.readBytes(
        writeR2000Document(document),
      ).entities.single;
      expect(line.colorIndex, nearestAciIndexForRgb(0x123456));
      expect(line.colorIndex, isNot(256));
    });

    test('keeps an unused dashed linetype through a save', () {
      final document = drawing(
        lineTypes: const [
          LineTypeDef(name: 'DASHED', pattern: [5, -5], patternLength: 10),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      final dashed = reopened.lineTypes['DASHED'];
      expect(dashed, isNotNull);
      expect(dashed!.pattern, [5, -5]);
      expect(dashed.patternLength, 10);
    });

    test('round-trips a layer line weight through the flag word', () {
      final document = drawing(
        layers: const [LayerDef(name: 'Walls', lineWeight: 50)],
      );
      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      expect(
        parsed.layers.values
            .firstWhere((layer) => layer.name == 'Walls')
            .lineWeight,
        11,
      );
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      expect(reopened.layers['Walls']!.lineWeight, 50);
    });

    test('round-trips a non-Standard dimension style', () {
      final document = drawing(
        dimStyles: const [
          DimStyleDef(
            name: 'ISO-25',
            textHeight: 3,
            arrowSize: 4,
            decimalPlaces: 3,
          ),
        ],
        entities: const [
          DimensionEntity(
            id: 0,
            styleName: 'ISO-25',
            definitionPoints: [Vec2.zero(), Vec2(10, 0), Vec2(10, 5)],
          ),
        ],
      );
      expect(canWriteR2000Document(document), isTrue);
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      expect(
        reopened.entities.whereType<DimensionEntity>().single.styleName,
        'ISO-25',
      );
      final style = reopened.dimStyles['ISO-25'];
      expect(style, isNotNull);
      expect(style!.textHeight, 3);
      expect(style.arrowSize, 4);
      expect(style.decimalPlaces, 3);
    });

    test('writes groups and multiline styles', () {
      final document = drawing();
      final first = document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      final second = document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(0, 5)),
      );
      document.putGroup(
        CadGroup(name: 'Pair', entityIds: [first.id, second.id]),
      );
      document.putMlineStyle(
        const MlineStyleDef(
          name: 'WIDE',
          description: 'Two parallel lines',
          flag: 1,
          lines: [MlineStyleLine(offset: 0.5), MlineStyleLine(offset: -0.5)],
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      final reopenedIds = reopened.entities
          .whereType<LineEntity>()
          .map((entity) => entity.id)
          .toSet();
      expect(reopened.groups['Pair']?.entityIds.toSet(), reopenedIds);
      // The group must reference the handles actually written, not the
      // document ids that the writer replaced with fresh handles.
      expect(reopenedIds.intersection({first.id, second.id}), isEmpty);
      final style = reopened.mlineStyles['WIDE'];
      expect(style, isNotNull);
      expect(style!.flag, 1);
      expect(style.lines, hasLength(2));
      expect(style.lines.first.offset, 0.5);
      expect(style.lines.last.offset, -0.5);
    });

    test('writes named plot settings', () {
      final document = drawing();
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      document.putPlotSettings(
        const PlotSettingsDef(
          name: 'A3 Landscape',
          printerCfgFile: 'DWG To PDF.pc3',
          paperSize: 'ISO_A3',
          plotFlags: 16,
          leftMargin: 5,
          bottomMargin: 10,
          rightMargin: 5,
          topMargin: 10,
          paperWidth: 420,
          paperHeight: 297,
          canonicalMediaName: 'ISO_A3_(420.00_x_297.00_MM)',
          plotPaperUnit: 1,
          plotRotationMode: 2,
          plotType: 3,
          plotWindowLowerLeftX: 1,
          plotWindowLowerLeftY: 2,
          plotWindowUpperRightX: 400,
          plotWindowUpperRightY: 280,
          paperUnits: 1,
          drawingUnits: 1000,
          stylesheet: 'acad.ctb',
          stdScaleType: 5,
          stdScaleFactor: 0.5,
          paperImageOriginX: 4,
          paperImageOriginY: 6,
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final settings = dwgToDocument(parsed).plotSettings['A3 Landscape'];
      expect(settings, isNotNull);
      expect(settings!.printerCfgFile, 'DWG To PDF.pc3');
      expect(settings.paperSize, 'ISO_A3');
      expect(settings.plotFlags, 16);
      expect(settings.leftMargin, 5);
      expect(settings.bottomMargin, 10);
      expect(settings.paperWidth, 420);
      expect(settings.paperHeight, 297);
      expect(settings.plotPaperUnit, 1);
      expect(settings.plotRotationMode, 2);
      expect(settings.plotType, 3);
      expect(settings.plotWindowUpperRightX, 400);
      expect(settings.drawingUnits, 1000);
      expect(settings.stylesheet, 'acad.ctb');
      expect(settings.stdScaleType, 5);
      expect(settings.stdScaleFactor, 0.5);
      expect(settings.paperImageOriginY, 6);
    });

    test('writes scales and dictionary variables', () {
      final document = drawing();
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      document.putScale(
        const CadScale(name: '1:2', paperUnits: 1, drawingUnits: 2),
      );
      document.putScale(const CadScale(name: '1:1', isUnitScale: true));
      document.putDictionaryVar(
        const CadDictionaryVar(name: 'CANNOSCALE', value: '1:2'),
      );
      document.putDictionaryVar(
        const CadDictionaryVar(name: 'HIDETEXT', value: '1'),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      expect(reopened.scales['1:2']!.drawingUnits, 2);
      expect(reopened.scales['1:1']!.isUnitScale, isTrue);
      expect(reopened.dictionaryVars['CANNOSCALE']!.value, '1:2');
      expect(reopened.dictionaryVars['HIDETEXT']!.value, '1');
    });

    test('writes materials', () {
      final document = drawing();
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      document.putMaterial(
        const CadMaterialDef(
          name: 'Brass',
          description: 'Brass',
          ambientColor: CadMaterialColor(flag: 1, factor: 0.5, rgb: 0x00ff00),
          diffuseColor: CadMaterialColor(flag: 1, factor: 0.8, rgb: 0x123456),
          specularMap: CadMaterialMap(
            blendFactor: 0.25,
            projection: 3,
            tiling: 2,
            autoTransform: 2,
            source: 1,
            filename: 'spec.png',
          ),
          refractionMap: CadMaterialMap(
            source: 2,
            texture: CadMaterialTexture(
              mode: 2,
              genProcType: 3,
              realValue: 0.75,
            ),
          ),
          specularGlossFactor: 0.7,
          opacityPercent: 0.9,
          refractionIndex: 1.5,
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      final material = reopened.materials['Brass'];
      expect(material, isNotNull);
      expect(material!.description, 'Brass');
      expect(material.ambientColor.flag, 1);
      expect(material.ambientColor.factor, 0.5);
      expect(material.ambientColor.rgb, 0x00ff00);
      expect(material.diffuseColor.rgb, 0x123456);
      expect(material.specularMap.blendFactor, 0.25);
      expect(material.specularMap.projection, 3);
      expect(material.specularMap.filename, 'spec.png');
      expect(material.refractionMap.source, 2);
      expect(material.refractionMap.texture!.genProcType, 3);
      expect(material.refractionMap.texture!.realValue, 0.75);
      expect(material.specularGlossFactor, 0.7);
      expect(material.opacityPercent, 0.9);
      expect(material.refractionIndex, 1.5);
      expect(
        material.diffuseMap.transformMatrix,
        CadMaterialMap.identityMatrix,
      );
    });

    test('writes an image dictionary and reactor', () {
      final document = drawing();
      document.addEntity(
        const ImageEntity(
          id: 0,
          reference: 'assets/logo.png',
          origin: Vec2(10, 10),
          uVector: Vec2(20, 0),
          vVector: Vec2(0, 10),
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));

      final rootEntry = parsed.otherObjects.values
          .where((object) => object.typeName == 'DICTIONARY')
          .map((object) => object.values['items'])
          .whereType<Map<Object?, Object?>>()
          .firstWhere((items) => items['ACAD_IMAGE_DICT'] is int);
      final dictionary =
          parsed.otherObjects[rootEntry['ACAD_IMAGE_DICT'] as int];
      final items = dictionary!.values['items'] as Map<Object?, Object?>;
      expect(items.keys, ['logo']);
      expect(items['logo'], parsed.imageDefs.keys.single);

      final reactors = parsed.otherObjects.values.where(
        (object) => object.typeName == 'IMAGEDEF_REACTOR',
      );
      expect(reactors, hasLength(1));
      expect(
        parsed.otherObjects.values.where(
          (object) => object.typeName == 'RASTERVARIABLES',
        ),
        hasLength(1),
      );
      expect(rootEntry['ACAD_IMAGE_VARS'], isNotNull);

      final reopened = dwgToDocument(parsed);
      expect(
        reopened.entities.whereType<ImageEntity>().single.reference,
        'assets/logo.png',
      );
    });

    test('writes visual styles', () {
      final document = drawing();
      document.addEntity(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
      );
      document.putVisualStyle(
        const CadVisualStyle(
          name: '2dWireframe',
          description: '2d Wireframe',
          styleType: 3,
          faceLightingModel: 2,
          faceLightingQuality: 1,
          faceColorMode: 1,
          faceOpacity: 1,
          faceSpecular: 5,
          faceMonoColor: CadColor.indexed(7),
          faceModifier: 2,
          edgeModel: 1,
          edgeStyle: 1,
          edgeObscuredColor: CadColor.indexed(257),
          edgeObscuredLineType: 1,
          edgeModifier: 8,
          edgeWidth: 1,
          edgeOverhang: 6,
          edgeJitter: 2,
          edgeSilhouetteWidth: 5,
          edgeHaloGap: 0,
          displaySettings: 13,
          displayBrightness: 0,
          displayShadowType: 0,
          internalOnly: true,
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      final style = reopened.visualStyles['2dWireframe'];
      expect(style, isNotNull);
      expect(style!.description, '2d Wireframe');
      expect(style.styleType, 3);
      expect(style.faceSpecular, 5);
      expect(style.faceMonoColor.value, 7);
      expect(style.edgeObscuredColor.value, 257);
      expect(style.edgeObscuredLineType, 1);
      expect(style.edgeWidth, 1);
      expect(style.edgeOverhang, 6);
      expect(style.displaySettings, 13);
      expect(style.internalOnly, isTrue);
    });

    test('writes multiline leader styles', () {
      final document = drawing();
      document.addEntity(
        MLeaderEntity(
          id: 0,
          vertices: Float64List.fromList([0, 0, 10, 10, 20, 10]),
          content: 'Callout',
          textPosition: const Vec2(20, 10),
          styleName: 'Wide',
        ),
      );
      document.putMLeaderStyle(
        const MLeaderStyleDef(
          name: 'Wide',
          description: 'Wide style',
          landingGap: 0.2,
          landingDistance: 0.5,
          hasLanding: false,
          lineWeight: -1,
          textHeight: 0.25,
          blockScaleX: 2,
          arrowHeadSize: 0.3,
        ),
      );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      final style = reopened.mleaderStyles['Wide'];
      expect(style, isNotNull);
      expect(style!.description, 'Wide style');
      expect(style.landingGap, 0.2);
      expect(style.landingDistance, 0.5);
      expect(style.hasLanding, isFalse);
      expect(style.lineWeight, -1);
      expect(style.textHeight, 0.25);
      expect(style.blockScaleX, 2);
      expect(style.arrowHeadSize, 0.3);
      expect(style.lineType.toUpperCase(), 'BYBLOCK');
      expect(reopened.entities.whereType<MLeaderEntity>(), hasLength(1));
    });

    test('writes multiple paper layouts with their own blocks', () {
      final document =
          drawing(
              entities: const [
                LineEntity(id: 0, start: Vec2.zero(), end: Vec2(10, 0)),
              ],
              blocks: const [
                BlockRecord(name: '*Paper_Space0', isLayoutBlock: true),
                BlockRecord(name: '*Paper_Space1', isLayoutBlock: true),
              ],
            )
            ..addLayout(
              const Layout(
                name: 'First',
                blockName: '*Paper_Space0',
                tabOrder: 1,
                paperWidth: 420,
                paperHeight: 297,
                viewports: [
                  PaperViewport(
                    paperBounds: Bounds2(0, 0, 100, 80),
                    modelCenter: Vec2(5, 5),
                    scale: 2,
                  ),
                ],
              ),
            )
            ..addLayout(
              const Layout(
                name: 'Second',
                blockName: '*Paper_Space1',
                tabOrder: 2,
                viewports: [
                  PaperViewport(
                    paperBounds: Bounds2(20, 20, 120, 100),
                    modelCenter: Vec2(3, 4),
                    scale: 1,
                  ),
                ],
              ),
            )
            ..addEntity(
              const TextEntity(
                id: 0,
                position: Vec2(10, 10),
                content: 'First sheet',
              ),
              blockName: '*Paper_Space0',
            )
            ..addEntity(
              const LineEntity(id: 0, start: Vec2(1, 1), end: Vec2(9, 9)),
              blockName: '*Paper_Space1',
            );

      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final reopened = dwgToDocument(parsed);
      final paperLayouts = reopened.layouts
          .where((layout) => !layout.isModelSpace)
          .toList();
      expect(
        paperLayouts.map((layout) => layout.name),
        containsAll(['First', 'Second']),
      );
      final first = paperLayouts.firstWhere((layout) => layout.name == 'First');
      final second = paperLayouts.firstWhere(
        (layout) => layout.name == 'Second',
      );
      expect(first.viewports, hasLength(1));
      expect(second.viewports, hasLength(1));
      expect(first.viewports.single.scale, 2);
      expect(second.viewports.single.scale, 1);
      expect(
        reopened
            .entitiesOf(first.blockName)
            .whereType<TextEntity>()
            .single
            .content,
        'First sheet',
      );
      expect(
        reopened.entitiesOf(second.blockName).whereType<LineEntity>(),
        hasLength(1),
      );
    });

    test('writes a paper layout viewport', () {
      final document =
          drawing(
            blocks: const [
              BlockRecord(name: '*Paper_Space0', isLayoutBlock: true),
            ],
          )..addLayout(
            const Layout(
              name: 'Sheet',
              blockName: '*Paper_Space0',
              viewports: [
                PaperViewport(
                  paperBounds: Bounds2(10, 20, 90, 120),
                  modelCenter: Vec2(5, 6),
                  scale: 2,
                  rotation: 0.3,
                  locked: true,
                  layer: 'Viewports',
                ),
              ],
            ),
          );
      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final source = parsed.entities.singleWhere(
        (entity) => entity.typeName == 'VIEWPORT',
      );
      expect(source.values.take(5), [50.0, 70.0, 0.0, 80.0, 100.0]);
      expect(source.values[17], 5);
      expect(source.values[18], 6);
      expect(source.values[12], 50); // 100 paper units at 1:2
      final reopened = dwgToDocument(parsed);
      final layout = reopened.layouts.firstWhere((row) => !row.isModelSpace);
      final viewport = layout.viewports.single;
      expect(viewport.paperBounds, const Bounds2(10, 20, 90, 120));
      expect(viewport.modelCenter, const Vec2(5, 6));
      expect(viewport.scale, 2);
      expect(viewport.rotation, 0.3);
      expect(viewport.isOn, isTrue);
      expect(viewport.locked, isTrue);
      expect(viewport.layer, 'Viewports');
    });

    test(
      'skips an anonymous dimension block instead of rejecting the save',
      () {
        final document = drawing(
          blocks: const [BlockRecord(name: '*D1', isAnonymous: true)],
          owned: {
            '*D1': [UnknownEntity(id: 0, originalType: 'SHAPE')],
          },
          entities: const [
            DimensionEntity(
              id: 0,
              blockName: '*D1',
              definitionPoints: [Vec2.zero(), Vec2(10, 0), Vec2(10, 5)],
            ),
          ],
        );
        expect(canWriteR2000Document(document), isTrue);
        final parsed = DwgReader.readBytes(writeR2000Document(document));
        expect(
          parsed.blocks.values.any((block) => block.name == '*D1'),
          isFalse,
        );
        final reopened = dwgToDocument(parsed);
        expect(reopened.entities.whereType<DimensionEntity>(), hasLength(1));
      },
    );

    test('exposes model and paper space when there are no user blocks', () {
      final parsed = DwgReader.readBytes(writeR2000Document(drawing()));
      final control = parsed.otherObjects.values.firstWhere(
        (object) => object.typeName == 'BLOCK_CONTROL',
      );
      expect(control.values['model_space'], isNotNull);
      expect(control.values['paper_space'], isNotNull);
    });

    test('approximates a true-colour layer with an ACI on R2000', () {
      final document = drawing(
        layers: const [LayerDef(name: 'RGB', color: CadColor.rgb(0x123456))],
      );
      expect(canWriteR2000Document(document), isTrue);
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      expect(
        reopened.layers['RGB']!.color,
        CadColor.indexed(nearestAciIndexForRgb(0x123456)),
      );
    });

    test('rejects customising a table record baked into the template', () {
      final style = drawing(
        textStyles: const [
          TextStyleDef(name: 'Standard', fontFamily: 'arial.ttf'),
        ],
      );
      expect(canWriteR2000Document(style), isFalse);
      final dashed = drawing(
        lineTypes: const [
          LineTypeDef(name: 'Continuous', pattern: [5, -5], patternLength: 10),
        ],
      );
      expect(canWriteR2000Document(dashed), isFalse);
    });

    test('rejects an entity with transparency', () {
      final document = drawing(
        entities: const [
          LineEntity(
            id: 0,
            start: Vec2.zero(),
            end: Vec2(5, 0),
            props: EntityProps(transparency: 40),
          ),
        ],
      );
      expect(canWriteR2000Document(document), isFalse);
    });

    test('writes drawing header settings that are numeric', () {
      final document =
          drawing(
              entities: const [
                LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
              ],
            )
            ..setHeaderVariable(r'$LTSCALE', '20')
            ..setHeaderVariable(r'$TEXTSIZE', '0.5');
      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      expect(parsed.headerVariables['LTSCALE'], 20);
      expect(parsed.headerVariables['TEXTSIZE'], 0.5);
      expect(parsed.entities.single.lineTypeScale, 1);
    });

    test('re-encodes the header for custom drawing settings', () {
      final document =
          drawing(entities: const [PointEntity(id: 0, position: Vec2(1, 2))])
            ..setHeaderVariable(r'$PDMODE', '3')
            ..setHeaderVariable(r'$PDSIZE', '2.5')
            ..setHeaderVariable(r'$INSUNITS', '6')
            ..setHeaderVariable(r'$CELTSCALE', '0.5');
      expect(canWriteR2000Document(document), isTrue);
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final header = parsed.headerVariables;
      expect(header['PDMODE'], 3);
      expect(header['PDSIZE'], 2.5);
      expect(header['INSUNITS'], 6);
      expect(header['CELTSCALE'], 0.5);
      // Fields after the changed values must still decode.
      expect(header['LTSCALE'], 1.0);
      expect(header['TEXTSIZE'], 0.2);
      expect(header['DIMASZ'], 0.18);
      final reopened = dwgToDocument(parsed);
      expect(reopened.headerVariables[r'$PDMODE'], '3');
      expect(reopened.headerVariables[r'$PDSIZE'], '2.5');
      expect(reopened.headerVariables[r'$INSUNITS'], '6');
      expect(reopened.headerVariables[r'$CELTSCALE'], '0.5');
    });

    test('re-encoding the template header preserves every variable', () {
      final template = const R2000Writer().writeEmptyTemplate();
      final before = DwgReader.readBytes(template).headerVariables;
      final after = DwgReader.readBytes(
        writeR2000HeaderSection(template, before),
      ).headerVariables;
      expect(after, before);
    });

    test('rejects invalid header settings', () {
      final mode = drawing()..setHeaderVariable(r'$PDMODE', '70000');
      expect(canWriteR2000Document(mode), isFalse);
      final size = drawing()..setHeaderVariable(r'$PDSIZE', 'not-a-number');
      expect(canWriteR2000Document(size), isFalse);
      final same = drawing()..setHeaderVariable(r'$LTSCALE', '1');
      expect(canWriteR2000Document(same), isTrue);
    });

    test('rejects documents the writer cannot represent', () {
      final document = drawing(
        entities: const [
          InsertEntity(id: 0, blockName: 'B', position: Vec2.zero()),
        ],
      );
      expect(canWriteR2000Document(document), isFalse);
    });

    test('advances HANDSEED past every written handle', () {
      final document = drawing(
        entities: [
          for (var i = 0; i < 120; i++)
            LineEntity(
              id: 0,
              start: Vec2(0, i.toDouble()),
              end: Vec2(1, i.toDouble()),
            ),
        ],
      );
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final maxHandle = parsed.entities
          .map((entity) => entity.handle)
          .fold(0, (a, b) => a > b ? a : b);
      final handseed = parsed.headerVariables['HANDSEED'] as List;
      expect(handseed[1] as int, greaterThan(maxHandle));
    });

    test('writes the three-point angular definition point first', () {
      final points = [
        const Vec2(5, 5), // def
        const Vec2(10, 0), // xline1
        const Vec2(0, 10), // xline2
        const Vec2(0, 0), // center
      ];
      final document = drawing(
        entities: [
          DimensionEntity(
            id: 0,
            dimensionType: 5,
            definitionPoints: points,
            textPosition: const Vec2(3, 3),
            measurement: 90,
          ),
        ],
      );
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      final dimension = reopened.entities.whereType<DimensionEntity>().single;
      expect(dimension.definitionPoints, points);
    });

    test('keeps the layout dictionary in sync with the layout objects', () {
      final document = drawing(
        entities: const [
          LineEntity(id: 0, start: Vec2.zero(), end: Vec2(5, 0)),
        ],
      );
      final parsed = DwgReader.readBytes(writeR2000Document(document));
      final root = parsed.otherObjects.values.firstWhere(
        (object) =>
            object.typeName == 'DICTIONARY' &&
            (object.values['items'] as Map?)?['ACAD_LAYOUT'] is int,
      );
      final layoutDictionary = parsed
          .otherObjects[(root.values['items'] as Map)['ACAD_LAYOUT'] as int]!;
      final names = (layoutDictionary.values['items'] as Map).keys;
      expect(
        names,
        containsAll(parsed.layouts.values.map((layout) => layout.name)),
      );
    });

    test('keeps a viewport off after a round trip', () {
      final document =
          drawing(
            blocks: const [
              BlockRecord(name: '*Paper_Space0', isLayoutBlock: true),
            ],
          )..addLayout(
            const Layout(
              name: 'Sheet',
              blockName: '*Paper_Space0',
              viewports: [
                PaperViewport(
                  paperBounds: Bounds2(0, 0, 10, 10),
                  modelCenter: Vec2(1, 1),
                  scale: 1,
                  isOn: false,
                ),
              ],
            ),
          );
      final reopened = dwgToDocument(
        DwgReader.readBytes(writeR2000Document(document)),
      );
      final viewport = reopened.layouts
          .firstWhere((layout) => !layout.isModelSpace)
          .viewports
          .single;
      expect(viewport.isOn, isFalse);
    });

    test('rejects new objects R2000 would truncate', () {
      final material = drawing()
        ..putMaterial(const CadMaterialDef(name: 'Glass', translucence: 0.5));
      expect(canWriteR2000Document(material), isFalse);

      final mline = drawing()
        ..putMlineStyle(
          const MlineStyleDef(
            name: 'WIDE',
            lines: [MlineStyleLine(offset: 0, lineType: 'Continuous')],
          ),
        );
      expect(canWriteR2000Document(mline), isFalse);
    });
  });
}
