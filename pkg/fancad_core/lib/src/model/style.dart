// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'style.freezed.dart';
part 'style.g.dart';

/// The common attribute block carried by every entity.
///
/// Kept separate from geometry so that a property edit (change layer, change
/// colour) produces a patch that does not touch the geometry payload.
@freezed
abstract class EntityProps with _$EntityProps {
  const EntityProps._();

  @JsonSerializable(includeIfNull: false)
  const factory EntityProps({
    @Default('0') String layer,
    @JsonKey(fromJson: cadColorFromJson, toJson: cadColorToJson)
    @Default(CadColor.byLayer())
    CadColor color,

    /// A line type name, or the literal `ByLayer` / `ByBlock` sentinels.
    @JsonKey(toJson: _omitByLayerName) @Default('ByLayer') String lineType,
    @JsonKey(toJson: _omitByLayerWeight)
    @Default(LineWeight.byLayer)
    int lineWeight,
    @JsonKey(toJson: _omitOne) @Default(1) double lineTypeScale,

    /// -1 means inherit from the layer.
    @JsonKey(toJson: _omitMinusOne) @Default(-1) int transparency,
    @JsonKey(toJson: _omitTrue) @Default(true) bool visible,

    /// Z offset preserved for DWG round-tripping in this 2D application.
    @JsonKey(toJson: _omitZero) @Default(0) double elevation,
  }) = _EntityProps;

  static const EntityProps defaults = EntityProps();

  factory EntityProps.fromJson(Map<String, Object?> json) =>
      _$EntityPropsFromJson(Map<String, dynamic>.from(json));
}

/// Colours cross the plugin and AI boundary as JSON, so the encoding is part
/// of the public contract: `'ByLayer'`, `'ByBlock'`, an integer ACI, or a
/// `'#rrggbb'` string.
Object? _colorToJson(CadColor color) => switch (color.kind) {
  ColorKind.byLayer => 'ByLayer',
  ColorKind.byBlock => 'ByBlock',
  ColorKind.indexed => color.value,
  ColorKind.trueColor => '#${color.value.toRadixString(16).padLeft(6, '0')}',
};

CadColor _colorFromJson(Object? value) {
  if (value == null) return const CadColor.byLayer();
  if (value is num) return CadColor.indexed(value.toInt());
  if (value is String) {
    if (value.toLowerCase() == 'byblock') return const CadColor.byBlock();
    if (value.toLowerCase() == 'bylayer') return const CadColor.byLayer();
    if (value.startsWith('#')) {
      final parsed = int.tryParse(value.substring(1), radix: 16);
      if (parsed != null) return CadColor.rgb(parsed & 0xFFFFFF);
    }
    final parsed = int.tryParse(value);
    if (parsed != null) return CadColor.indexed(parsed);
  }
  return const CadColor.byLayer();
}

/// Public helpers so other libraries can reuse the wire encoding.
Object? cadColorToJson(CadColor color) => _colorToJson(color);
CadColor cadColorFromJson(Object? value) => _colorFromJson(value);

Object? _omitByLayerName(String value) => value == 'ByLayer' ? null : value;
Object? _omitByLayerWeight(int value) =>
    value == LineWeight.byLayer ? null : value;
Object? _omitOne(double value) => value == 1 ? null : value;
Object? _omitMinusOne(int value) => value == -1 ? null : value;
Object? _omitTrue(bool value) => value ? null : value;
Object? _omitZero(double value) => value == 0 ? null : value;

/// Sentinel line weight values, matching DXF group code 370 semantics.
class LineWeight {
  const LineWeight._();

  /// Inherit from the entity's layer.
  static const int byLayer = -1;

  /// Inherit from the containing block reference.
  static const int byBlock = -2;

  /// Use the document default.
  static const int byDefault = -3;

  /// Hairline: always one device pixel.
  static const int zero = 0;

  /// DWG / the reference decoder store the three inherit sentinels as these bytes.
  static const int _dwgByLayer = 29;
  static const int _dwgByBlock = 30;
  static const int _dwgByDefault = 31;

  /// Maps a DWG or DXF lineweight onto [byLayer] / [byBlock] / [byDefault].
  ///
  /// the reference decoder hands us 29/30/31 for the inherit sentinels. Treated as
  /// hundredths of a millimetre they become a 0.3 mm stroke, so every
  /// ByLayer line on a Default layer draws thicker than the author asked.
  static int normalize(int weight) => switch (weight) {
    _dwgByLayer => byLayer,
    _dwgByBlock => byBlock,
    _dwgByDefault => byDefault,
    _ => weight,
  };

  /// Standard line weights in hundredths of a millimetre, in the order a DWG
  /// LAYER stores them in the five-bit field of its flag word.
  ///
  /// Layers differ from entities: an entity carries the weight directly,
  /// while a layer carries an index into this table, plus the same 29/30/31
  /// inherit sentinels. Treating `7` as 0.07 mm instead of 0.25 mm made every
  /// authored layer weight draw far too thin.
  static const List<int> dwgLayerWeights = [
    0,
    5,
    9,
    13,
    15,
    18,
    20,
    25,
    30,
    35,
    40,
    50,
    53,
    60,
    70,
    80,
    90,
    100,
    106,
    120,
    140,
    158,
    200,
    211,
  ];

  /// Converts a DWG LAYER line-weight code to hundredths of a millimetre.
  static int fromDwgLayer(int code) {
    if (code >= 0 && code < dwgLayerWeights.length) {
      return dwgLayerWeights[code];
    }
    return normalize(code);
  }

  /// Converts hundredths of a millimetre to the fifth-bit DWG LAYER code,
  /// choosing the closest standard weight when [weight] is not one of them.
  static int toDwgLayer(int weight) {
    final normalized = normalize(weight);
    return switch (normalized) {
      byLayer => 29,
      byBlock => 30,
      byDefault => 31,
      _ when normalized <= 0 => 0,
      _ => _nearestDwgLayer(normalized),
    };
  }

  static int _nearestDwgLayer(int weight) {
    var best = 0;
    var bestDistance = 1 << 30;
    for (var i = 0; i < dwgLayerWeights.length; i++) {
      final distance = (dwgLayerWeights[i] - weight).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }

  /// Line weights are stored in hundredths of a millimetre.
  static double toMillimetres(int weight) => weight <= 0 ? 0 : weight / 100;

  /// Parses a user or script value into a DXF lineweight.
  ///
  /// Keywords are `ByLayer`, `ByBlock`, `Default` and `hairline`. A number
  /// at most 2.11 is millimetres; a larger integer is already hundredths
  /// (`25` and `0.25` both mean 0.25 mm).
  static int? tryParse(String raw) {
    final lower = raw.trim().toLowerCase();
    final hadMm = lower.contains('mm');
    final text = lower.replaceAll('mm', '').trim();
    if (text == 'bylayer') return byLayer;
    if (text == 'byblock') return byBlock;
    if (text == 'default' || text == 'bydefault') return byDefault;
    if (text == 'hairline') return zero;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < 0) return null;
    if (value == 0) return zero;
    final asMillimetres = hadMm || text.contains('.') || value <= 2.11;
    final hundredths = asMillimetres ? (value * 100).round() : value.round();
    if (hundredths > 211) return null;
    return hundredths;
  }
}

/// How an entity's colour is determined.
enum ColorKind { byLayer, byBlock, indexed, trueColor }

/// An entity colour: an AutoCAD Color Index, a 24-bit RGB value, or one of the
/// two inheritance sentinels.
@immutable
class CadColor {
  const CadColor.byLayer() : kind = ColorKind.byLayer, value = 256;
  const CadColor.byBlock() : kind = ColorKind.byBlock, value = 0;

  /// An AutoCAD Color Index in `[1, 255]`.
  const CadColor.indexed(int index) : kind = ColorKind.indexed, value = index;

  /// A packed `0xRRGGBB` value.
  const CadColor.rgb(int rgb) : kind = ColorKind.trueColor, value = rgb;

  final ColorKind kind;
  final int value;

  bool get isInherited =>
      kind == ColorKind.byLayer || kind == ColorKind.byBlock;

  @override
  bool operator ==(Object other) =>
      other is CadColor && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);

  @override
  String toString() => switch (kind) {
    ColorKind.byLayer => 'ByLayer',
    ColorKind.byBlock => 'ByBlock',
    ColorKind.indexed => 'ACI($value)',
    ColorKind.trueColor => 'RGB(#${value.toRadixString(16).padLeft(6, '0')})',
  };
}

/// A layer definition.
@freezed
abstract class LayerDef with _$LayerDef {
  const LayerDef._();

  const factory LayerDef({
    required String name,
    @Default(CadColor.indexed(7)) CadColor color,
    @Default('Continuous') String lineType,
    @Default(LineWeight.byDefault) int lineWeight,
    @Default(true) bool visible,
    @Default(false) bool frozen,
    @Default(false) bool locked,
    @Default(true) bool plottable,

    /// 0 = opaque, 90 = nearly invisible, matching the AutoCAD scale.
    @Default(0) int transparency,
  }) = _LayerDef;

  /// Whether entities on this layer participate in rendering and selection.
  bool get isEffectivelyVisible => visible && !frozen;

  /// Whether entities on this layer may be edited.
  bool get isEditable => !locked && isEffectivelyVisible;

  @override
  String toString() => 'LayerDef($name)';
}

/// A dash pattern definition.
///
/// [pattern] holds alternating dash / gap lengths in drawing units; a negative
/// value is a gap, a zero is a dot. An empty pattern means a solid line.
@freezed
abstract class LineTypeDef with _$LineTypeDef {
  const LineTypeDef._();

  const factory LineTypeDef({
    required String name,
    @Default('') String description,
    @Default([]) List<double> pattern,
    @Default(0) double patternLength,
  }) = _LineTypeDef;

  static const LineTypeDef continuous = LineTypeDef(
    name: 'Continuous',
    description: 'Solid line',
  );

  static const LineTypeDef dashed = LineTypeDef(
    name: 'DASHED',
    description: 'Dashed __ __ __',
    pattern: [12, -6],
    patternLength: 18,
  );

  static const LineTypeDef hidden = LineTypeDef(
    name: 'HIDDEN',
    description: 'Hidden __ __ __',
    pattern: [6, -3],
    patternLength: 9,
  );

  static const LineTypeDef center = LineTypeDef(
    name: 'CENTER',
    description: 'Center ____ _ ____ _',
    pattern: [24, -6, 6, -6],
    patternLength: 42,
  );

  static const LineTypeDef phantom = LineTypeDef(
    name: 'PHANTOM',
    description: 'Phantom ____ _ _ ____',
    pattern: [24, -6, 6, -6, 6, -6],
    patternLength: 54,
  );

  static const LineTypeDef dot = LineTypeDef(
    name: 'DOT',
    description: 'Dot . . . .',
    pattern: [0, -6],
    patternLength: 6,
  );

  static const LineTypeDef dashdot = LineTypeDef(
    name: 'DASHDOT',
    description: 'Dash dot __ . __ .',
    pattern: [12, -6, 0, -6],
    patternLength: 24,
  );

  static const LineTypeDef divide = LineTypeDef(
    name: 'DIVIDE',
    description: 'Divide __ . . __ . .',
    pattern: [12, -6, 0, -6, 0, -6],
    patternLength: 30,
  );

  /// The stock patterns CHANGE LINETYPE can install when a drawing has none.
  static const List<LineTypeDef> builtins = [
    continuous,
    dashed,
    hidden,
    center,
    phantom,
    dot,
    dashdot,
    divide,
  ];

  /// Looks up a stock pattern by name, ignoring case.
  static LineTypeDef? builtin(String name) {
    final key = name.toLowerCase();
    for (final def in builtins) {
      if (def.name.toLowerCase() == key) return def;
    }
    return null;
  }

  bool get isSolid => pattern.isEmpty || patternLength <= 0;

  /// Dash lengths as positive magnitudes, starting with a drawn segment.
  /// Dots (zero-length dashes) are widened slightly so they remain visible.
  List<double> get dashArray {
    if (isSolid) return const [];
    return [
      for (final segment in pattern)
        segment == 0 ? patternLength * 0.01 : segment.abs(),
    ];
  }

  @override
  String toString() => 'LineTypeDef($name)';
}

/// A text style definition.
@freezed
abstract class TextStyleDef with _$TextStyleDef {
  const TextStyleDef._();

  const factory TextStyleDef({
    required String name,

    /// The SHX or TTF font name recorded in the drawing.
    @Default('txt') String fontFamily,

    /// The secondary font used for CJK glyphs in SHX-based styles.
    @Default('') String bigFontFamily,

    /// A fixed height, or 0 when the height comes from each text entity.
    @Default(0) double height,
    @Default(1) double widthFactor,
    @Default(0) double obliqueAngle,
    @Default(false) bool backwards,
    @Default(false) bool upsideDown,
  }) = _TextStyleDef;

  static const TextStyleDef standard = TextStyleDef(name: 'Standard');

  /// A hint that this family is meant to be a shape font.
  ///
  /// Rendering does not gate on this: the emitter asks the loaded table for
  /// the family, so a drawing that records `romand` without an extension still
  /// strokes. This stays for preload and missing-font reporting, where a name
  /// that looks like a shape font is worth resolving and warning about.
  bool get isShxFont =>
      fontFamily.toLowerCase().endsWith('.shx') ||
      const {
        'txt',
        'simplex',
        'romans',
        'italic',
        'monotxt',
      }.contains(fontFamily.toLowerCase());

  @override
  String toString() => 'TextStyleDef($name)';
}

/// A dimension style. Only the subset needed to draw and regenerate linear
/// dimensions is modelled for now.
@freezed
abstract class DimStyleDef with _$DimStyleDef {
  const DimStyleDef._();

  const factory DimStyleDef({
    required String name,
    @Default(2.5) double textHeight,
    @Default(2.5) double arrowSize,
    @Default(0.625) double extensionLineOffset,
    @Default(1.25) double extensionLineExtend,
    @Default(0.625) double textGap,
    @Default(1) double scale,
    @Default(2) int decimalPlaces,
    @Default('Standard') String textStyle,
  }) = _DimStyleDef;

  static const DimStyleDef standard = DimStyleDef(name: 'Standard');

  /// Overall scale used when regenerating geometry. Non-positive values
  /// collapse to 1 so a broken style cannot hide the dimension.
  double get overallScale => scale > 0 && scale.isFinite ? scale : 1;

  double get scaledTextHeight => textHeight * overallScale;
  double get scaledArrowSize => arrowSize * overallScale;
  double get scaledExtensionOffset => extensionLineOffset * overallScale;
  double get scaledExtensionExtend => extensionLineExtend * overallScale;

  /// DIMDEC, clamped to the 0–8 range AutoCAD accepts.
  int get clampedDecimals {
    if (decimalPlaces < 0) return 0;
    if (decimalPlaces > 8) return 8;
    return decimalPlaces;
  }

  @override
  String toString() => 'DimStyleDef($name)';
}

/// A named selection set stored in the ACAD_GROUP dictionary.
@immutable
class CadGroup {
  const CadGroup({
    required this.name,
    this.unnamed = 0,
    this.selectable = 1,
    this.entityIds = const [],
  });

  final String name;

  /// 1 when AutoCAD created the group for an unnamed selection.
  final int unnamed;

  /// 1 when the group is selectable in the editor.
  final int selectable;

  final List<int> entityIds;

  CadGroup copyWith({
    String? name,
    int? unnamed,
    int? selectable,
    List<int>? entityIds,
  }) => CadGroup(
    name: name ?? this.name,
    unnamed: unnamed ?? this.unnamed,
    selectable: selectable ?? this.selectable,
    entityIds: entityIds ?? this.entityIds,
  );

  @override
  String toString() => 'CadGroup($name)';
}

/// One parallel line inside an MLINESTYLE.
@immutable
class MlineStyleLine {
  const MlineStyleLine({
    required this.offset,
    this.color = const CadColor.byLayer(),
    this.lineType = 'ByLayer',
  });

  final double offset;
  final CadColor color;
  final String lineType;

  @override
  String toString() => 'MlineStyleLine($offset)';
}

/// A named multiline style stored in the ACAD_MLINESTYLE dictionary.
@immutable
class MlineStyleDef {
  const MlineStyleDef({
    required this.name,
    this.description = '',
    this.flag = 0,
    this.fillColor = const CadColor.byLayer(),
    this.startAngle = 1.5707963267948966,
    this.endAngle = 1.5707963267948966,
    this.lines = const [],
  });

  final String name;
  final String description;

  /// Bit 1 fills between the outer lines; bit 2 draws miters; the remaining
  /// bits select end caps.
  final int flag;
  final CadColor fillColor;
  final double startAngle;
  final double endAngle;
  final List<MlineStyleLine> lines;

  static const MlineStyleDef standard = MlineStyleDef(name: 'Standard');

  @override
  String toString() => 'MlineStyleDef($name)';
}

/// A named page setup stored in the ACAD_PLOTSETTINGS dictionary.
///
/// The DWG object itself has no name; the dictionary key supplies it. Every
/// field except the shade-plot trio is part of the R2000 `AcDbPlotSettings`
/// record. Later files also carry shade-plot settings, which are retained for
/// reading even though the R2000 writer cannot emit them.
@immutable
class PlotSettingsDef {
  const PlotSettingsDef({
    required this.name,
    this.printerCfgFile = '',
    this.paperSize = '',
    this.plotFlags = 0,
    this.leftMargin = 0,
    this.bottomMargin = 0,
    this.rightMargin = 0,
    this.topMargin = 0,
    this.paperWidth = 0,
    this.paperHeight = 0,
    this.canonicalMediaName = '',
    this.plotOriginX = 0,
    this.plotOriginY = 0,
    this.plotPaperUnit = 0,
    this.plotRotationMode = 0,
    this.plotType = 0,
    this.plotWindowLowerLeftX = 0,
    this.plotWindowLowerLeftY = 0,
    this.plotWindowUpperRightX = 0,
    this.plotWindowUpperRightY = 0,
    this.plotViewName = '',
    this.paperUnits = 0,
    this.drawingUnits = 0,
    this.stylesheet = '',
    this.stdScaleType = 0,
    this.stdScaleFactor = 0,
    this.paperImageOriginX = 0,
    this.paperImageOriginY = 0,
    this.shadeplotType = 0,
    this.shadeplotResolutionLevel = 0,
    this.shadeplotCustomDpi = 0,
  });

  final String name;
  final String printerCfgFile;
  final String paperSize;
  final int plotFlags;
  final double leftMargin;
  final double bottomMargin;
  final double rightMargin;
  final double topMargin;
  final double paperWidth;
  final double paperHeight;
  final String canonicalMediaName;
  final double plotOriginX;
  final double plotOriginY;
  final int plotPaperUnit;
  final int plotRotationMode;
  final int plotType;
  final double plotWindowLowerLeftX;
  final double plotWindowLowerLeftY;
  final double plotWindowUpperRightX;
  final double plotWindowUpperRightY;
  final String plotViewName;
  final double paperUnits;
  final double drawingUnits;
  final String stylesheet;
  final int stdScaleType;
  final double stdScaleFactor;
  final double paperImageOriginX;
  final double paperImageOriginY;
  final int shadeplotType;
  final int shadeplotResolutionLevel;
  final int shadeplotCustomDpi;

  @override
  String toString() => 'PlotSettingsDef($name)';
}

/// One entry in the ACAD_SCALELIST dictionary.
@immutable
class CadScale {
  const CadScale({
    required this.name,
    this.flag = 0,
    this.paperUnits = 1,
    this.drawingUnits = 1,
    this.isUnitScale = false,
  });

  final String name;
  final int flag;
  final double paperUnits;
  final double drawingUnits;
  final bool isUnitScale;

  static const CadScale oneToOne = CadScale(name: '1:1', isUnitScale: true);

  @override
  String toString() => 'CadScale($name)';
}

/// One entry in the AcDbVariableDictionary.
///
/// [schema] is the raw discriminator byte from the DWG record; it is 0 for
/// every string-valued variable in practice.
@immutable
class CadDictionaryVar {
  const CadDictionaryVar({
    required this.name,
    required this.value,
    this.schema = 0,
  });

  final String name;
  final String value;
  final int schema;

  @override
  String toString() => 'CadDictionaryVar($name)';
}

/// A named multiline-leader style stored in the ACAD_MLEADERSTYLE dictionary.
///
/// The DWG object carries no name of its own; the dictionary key supplies it.
/// Fields introduced after R2000 (attach direction, text-extended) are omitted
/// because the R2000 writer cannot emit them.
@immutable
class MLeaderStyleDef {
  const MLeaderStyleDef({
    required this.name,
    this.contentType = 2,
    this.mleaderOrder = 1,
    this.leaderOrder = 0,
    this.maxPoints = 2,
    this.firstSegmentAngle = 0,
    this.secondSegmentAngle = 0,
    this.leaderType = 0,
    this.lineColor = const CadColor.byLayer(),
    this.lineType = 'ByBlock',
    this.lineWeight = -2,
    this.hasLanding = true,
    this.landingGap = 0.09,
    this.hasDogleg = true,
    this.landingDistance = 0.36,
    this.description = 'Standard',
    this.arrowHeadName = '',
    this.arrowHeadSize = 0.18,
    this.textDefault = '',
    this.textStyle = 'Standard',
    this.attachLeft = 1,
    this.attachRight = 1,
    this.textAngleType = 1,
    this.textAlignType = 0,
    this.textColor = const CadColor.byLayer(),
    this.textHeight = 0.18,
    this.hasTextFrame = false,
    this.textAlwaysLeft = false,
    this.alignSpace = 0.18,
    this.blockName = '',
    this.blockColor = const CadColor.byLayer(),
    this.blockScaleX = 1,
    this.blockScaleY = 1,
    this.blockScaleZ = 1,
    this.useBlockScale = true,
    this.blockRotation = 0,
    this.useBlockRotation = true,
    this.blockConnection = 0,
    this.scale = 1,
    this.isChanged = false,
    this.isAnnotative = false,
    this.breakSize = 0.125,
  });

  final String name;
  final int contentType;
  final int mleaderOrder;
  final int leaderOrder;
  final int maxPoints;
  final double firstSegmentAngle;
  final double secondSegmentAngle;
  final int leaderType;
  final CadColor lineColor;
  final String lineType;
  final int lineWeight;
  final bool hasLanding;
  final double landingGap;
  final bool hasDogleg;
  final double landingDistance;
  final String description;

  /// Block name for a custom arrow head; empty keeps the built-in arrow.
  final String arrowHeadName;
  final double arrowHeadSize;
  final String textDefault;
  final String textStyle;
  final int attachLeft;
  final int attachRight;
  final int textAngleType;
  final int textAlignType;
  final CadColor textColor;
  final double textHeight;
  final bool hasTextFrame;
  final bool textAlwaysLeft;
  final double alignSpace;

  /// Block name used when the leader content is a block; empty means MTEXT.
  final String blockName;
  final CadColor blockColor;
  final double blockScaleX;
  final double blockScaleY;
  final double blockScaleZ;
  final bool useBlockScale;
  final double blockRotation;
  final bool useBlockRotation;
  final int blockConnection;
  final double scale;
  final bool isChanged;
  final bool isAnnotative;
  final double breakSize;

  @override
  String toString() => 'MLeaderStyleDef($name)';
}

/// A named visual style stored in the ACAD_VISUALSTYLE dictionary.
///
/// The R2000 record carries the pre-2010 field set: face, edge and display
/// settings without the later per-field "override" bytes.
@immutable
class CadVisualStyle {
  const CadVisualStyle({
    required this.name,
    this.description = '',
    this.styleType = 0,
    this.faceLightingModel = 2,
    this.faceLightingQuality = 1,
    this.faceColorMode = 1,
    this.faceOpacity = 0,
    this.faceSpecular = 30,
    this.faceMonoColor = const CadColor.indexed(7),
    this.faceModifier = 2,
    this.edgeModel = 0,
    this.edgeStyle = 0,
    this.edgeIntersectionColor = const CadColor.indexed(7),
    this.edgeObscuredColor = const CadColor.byLayer(),
    this.edgeObscuredLineType = 1,
    this.edgeCreaseAngle = 1,
    this.edgeModifier = 8,
    this.edgeColor = const CadColor.indexed(7),
    this.edgeOpacity = 1,
    this.edgeWidth = 1,
    this.edgeOverhang = 6,
    this.edgeJitter = 2,
    this.edgeSilhouetteColor = const CadColor.indexed(7),
    this.edgeSilhouetteWidth = 5,
    this.edgeHaloGap = 0,
    this.edgeIsolines = 0,
    this.edgeDoHidePrecision = false,
    this.edgeStyleApply = 0,
    this.edgeIntersectionLineType = 1,
    this.displaySettings = 13,
    this.displayBrightness = 0,
    this.displayShadowType = 0,
    this.internalOnly = true,
  });

  final String name;
  final String description;
  final int styleType;
  final int faceLightingModel;
  final int faceLightingQuality;
  final int faceColorMode;
  final double faceOpacity;
  final double faceSpecular;
  final CadColor faceMonoColor;
  final int faceModifier;
  final int edgeModel;
  final int edgeStyle;
  final CadColor edgeIntersectionColor;
  final CadColor edgeObscuredColor;
  final int edgeObscuredLineType;
  final double edgeCreaseAngle;
  final int edgeModifier;
  final CadColor edgeColor;
  final double edgeOpacity;
  final int edgeWidth;
  final int edgeOverhang;
  final int edgeJitter;
  final CadColor edgeSilhouetteColor;
  final int edgeSilhouetteWidth;
  final int edgeHaloGap;
  final int edgeIsolines;
  final bool edgeDoHidePrecision;
  final int edgeStyleApply;
  final int edgeIntersectionLineType;
  final int displaySettings;
  final int displayBrightness;
  final int displayShadowType;
  final bool internalOnly;

  @override
  String toString() => 'CadVisualStyle($name)';
}

/// One colour channel of a material.
@immutable
class CadMaterialColor {
  const CadMaterialColor({this.flag = 0, this.factor = 1, this.rgb = 0});

  /// 0 uses the current colour, 1 overrides it with [rgb].
  final int flag;
  final double factor;
  final int rgb;

  static const value = CadMaterialColor();

  @override
  String toString() => 'CadMaterialColor($flag, $factor, $rgb)';
}

/// A procedural texture attached to a material map.
@immutable
class CadMaterialTexture {
  const CadMaterialTexture({
    this.name = '',
    this.mode = 0,
    this.color1 = CadMaterialColor.value,
    this.color2 = CadMaterialColor.value,
    this.genProcType = 0,
    this.boolValue = false,
    this.intValue = 0,
    this.realValue = 0,
    this.colorValue = const CadColor.indexed(7),
    this.textValue = '',
    this.children = const [],
    this.tableEnd = false,
  });

  /// The parent's `genprocname` when this texture is nested.
  final String name;

  /// 0 wood, 1 marble, 2 generic.
  final int mode;
  final CadMaterialColor color1;
  final CadMaterialColor color2;

  /// Generic texture value type: 1 bool, 2 int, 3 real, 4 colour, 5 text,
  /// 6 nested texture list.
  final int genProcType;
  final bool boolValue;
  final int intValue;
  final double realValue;
  final CadColor colorValue;
  final String textValue;
  final List<CadMaterialTexture> children;
  final bool tableEnd;

  @override
  String toString() => 'CadMaterialTexture($name, mode $mode)';
}

/// One texture map channel of a material.
@immutable
class CadMaterialMap {
  const CadMaterialMap({
    this.blendFactor = 1,
    this.projection = 2,
    this.tiling = 1,
    this.autoTransform = 1,
    this.transformMatrix = identityMatrix,
    this.source = 1,
    this.filename = '',
    this.texture,
  });

  static const identityMatrix = <double>[
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ];

  final double blendFactor;

  /// 0 inherit, 1 planar, 2 box, 3 cylinder, 4 sphere.
  final int projection;

  /// 0 inherit, 1 tile, 2 crop, 3 clamp, 4 mirror.
  final int tiling;

  /// 1 none, 2 scale to current, 4 with current block transform.
  final int autoTransform;

  /// 16 values in row-major order.
  final List<double> transformMatrix;

  /// 0 scene, 1 file, 2 procedural.
  final int source;
  final String filename;
  final CadMaterialTexture? texture;

  @override
  String toString() => 'CadMaterialMap(source $source)';
}

/// A named material stored in the ACAD_MATERIAL dictionary.
///
/// Fields added in R2007 and later are retained on read but cannot be written
/// back into an R2000 file.
@immutable
class CadMaterialDef {
  const CadMaterialDef({
    required this.name,
    this.description = '',
    this.ambientColor = CadMaterialColor.value,
    this.diffuseColor = CadMaterialColor.value,
    this.specularColor = CadMaterialColor.value,
    this.diffuseMap = const CadMaterialMap(),
    this.specularMap = const CadMaterialMap(),
    this.reflectionMap = const CadMaterialMap(),
    this.opacityMap = const CadMaterialMap(),
    this.bumpMap = const CadMaterialMap(),
    this.refractionMap = const CadMaterialMap(source: 0),
    this.specularGlossFactor = 0.5,
    this.opacityPercent = 1,
    this.refractionIndex = 1,
    this.translucence = 0,
    this.selfIllumination = 0,
    this.reflectivity = 0,
    this.illuminationModel = 0,
    this.channelFlags = 0,
    this.mode = 0,
  });

  final String name;
  final String description;
  final CadMaterialColor ambientColor;
  final CadMaterialColor diffuseColor;
  final CadMaterialColor specularColor;
  final CadMaterialMap diffuseMap;
  final CadMaterialMap specularMap;
  final CadMaterialMap reflectionMap;
  final CadMaterialMap opacityMap;
  final CadMaterialMap bumpMap;
  final CadMaterialMap refractionMap;
  final double specularGlossFactor;
  final double opacityPercent;
  final double refractionIndex;
  final double translucence;
  final double selfIllumination;
  final double reflectivity;
  final int illuminationModel;
  final int channelFlags;
  final int mode;

  @override
  String toString() => 'CadMaterialDef($name)';
}

/// Drawing-wide raster settings stored in ACAD_IMAGE_VARS.
@immutable
class CadRasterVariables {
  const CadRasterVariables({
    this.imageFrame = 1,
    this.imageQuality = 1,
    this.units = 5,
  });

  /// 0 no frame/snapshot, 1 frame, 2 snapshot.
  final int imageFrame;

  /// 0 draft, 1 high.
  final int imageQuality;

  /// Raster image units.
  final int units;

  @override
  String toString() => 'CadRasterVariables($imageFrame, $imageQuality, $units)';
}

/// Drawing-wide wipeout settings stored in ACAD_WIPEOUT_VARS.
@immutable
class CadWipeoutVariables {
  const CadWipeoutVariables({this.displayFrame = 1});

  final int displayFrame;

  @override
  String toString() => 'CadWipeoutVariables($displayFrame)';
}
