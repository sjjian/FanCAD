import 'package:fancad_core/src/core.dart';
import 'package:test/test.dart';

void main() {
  test('fromData copies every symbol and object table', () {
    final source = CadDocument()
      ..putGroup(const CadGroup(name: 'Pair', entityIds: [1, 2]))
      ..putMaterial(const CadMaterialDef(name: 'Glass'))
      ..putMlineStyle(const MlineStyleDef(name: 'WIDE'))
      ..putMLeaderStyle(const MLeaderStyleDef(name: 'Note'))
      ..putVisualStyle(const CadVisualStyle(name: 'Realistic'))
      ..putPlotSettings(const PlotSettingsDef(name: 'A3'))
      ..putScale(const CadScale(name: '1:10', paperUnits: 1, drawingUnits: 10))
      ..putDictionaryVar(const CadDictionaryVar(name: 'MYVAR', value: 'x'))
      ..putRasterVariables(const CadRasterVariables(imageFrame: 2))
      ..putWipeoutVariables(const CadWipeoutVariables(displayFrame: 0))
      ..setHeaderVariable(r'$INSUNITS', '4');

    final copied = CadDocument.fromData(source);

    expect(copied.groups['Pair']?.entityIds, [1, 2]);
    expect(copied.materials['Glass'], isNotNull);
    expect(copied.mlineStyles['WIDE'], isNotNull);
    expect(copied.mleaderStyles['Note'], isNotNull);
    expect(copied.visualStyles['Realistic'], isNotNull);
    expect(copied.plotSettings['A3'], isNotNull);
    expect(copied.scales['1:10']?.drawingUnits, 10);
    expect(copied.dictionaryVars['MYVAR']?.value, 'x');
    expect(copied.rasterVariables?.imageFrame, 2);
    expect(copied.wipeoutVariables?.displayFrame, 0);
    expect(copied.headerVariables[r'$INSUNITS'], '4');

    final line = copied.addEntity(
      const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(1, 0)),
    );
    expect(line.id, greaterThan(0));
  });

  test('AdvancedCadEngine.fromDocument keeps the tables too', () {
    final source = CadDocument()
      ..putGroup(const CadGroup(name: 'Pair', entityIds: [1, 2]))
      ..putMaterial(const CadMaterialDef(name: 'Glass'));

    final engine = AdvancedCadEngine.fromDocument(source);
    addTearDown(engine.dispose);

    expect(engine.session.document.groups['Pair'], isNotNull);
    expect(engine.session.document.materials['Glass'], isNotNull);
  });
}
