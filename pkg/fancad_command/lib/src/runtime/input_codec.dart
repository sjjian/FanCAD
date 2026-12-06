import 'dart:convert';

import '../spec/command_run.dart';
import '../spec/input_decl.dart';
import 'package:fancad_core/fancad_core.dart';

/// Parses a point, a vertex list, a set of ids or a window from a caller value.
///
/// AI, MCP and scripts send shorthand shapes; tagged values are accepted too.
/// Every host funnels through here so a declared kind and the value a command
/// receives cannot drift apart.
Vec2? parsePointValue(Object? value) {
  if (value == null) return null;
  if (value is Vec2) return value;
  if (value is Map) {
    final x = value['x'];
    final y = value['y'];
    if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
    return null;
  }
  if (value is List && value.length >= 2) {
    final x = value[0];
    final y = value[1];
    if (x is num && y is num) return Vec2(x.toDouble(), y.toDouble());
    if (x is String && y is String) {
      final px = double.tryParse(x);
      final py = double.tryParse(y);
      if (px != null && py != null) return Vec2(px, py);
    }
    return null;
  }
  if (value is String) return CoordinateParser.parse(value);
  return null;
}

/// Parses a run of vertices.
///
/// Models often send a JSON string, a `{points: ...}` wrapper, a map keyed by
/// index, or a flat `[x1, y1, x2, y2]` list. Those still have to become
/// vertices.
List<Vec2> parsePointsValue(Object? value) {
  if (value == null) return const [];
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return const [];
    try {
      return parsePointsValue(jsonDecode(trimmed));
    } catch (_) {
      // Pairs are separated by `;` or whitespace, and a pair is `x,y`. A space
      // is ambiguous until the comma is pinned down first: `10 , 20` is one
      // pair, while `10,20 30,40` is two.
      final pairs = [
        for (final part
            in trimmed.replaceAll(RegExp(r'\s*,\s*'), ',').split(RegExp(r'[;\s]+')))
          if (part.contains(',')) ?parsePointValue(part),
      ];
      return pairs;
    }
  }
  if (value is Map) {
    final nested = value['points'] ?? value['vertices'];
    if (nested != null && !identical(nested, value)) {
      return parsePointsValue(nested);
    }
    final keys = value.keys.map((key) => '$key').toList()..sort();
    return [for (final key in keys) ?parsePointValue(value[key])];
  }
  if (value is! List) return const [];
  final asPoints = [for (final item in value) ?parsePointValue(item)];
  if (asPoints.length >= 2) return asPoints;
  if (value.length >= 4) {
    final flat = <Vec2>[];
    for (var i = 0; i + 1 < value.length; i += 2) {
      final point = parsePointValue([value[i], value[i + 1]]);
      if (point != null) flat.add(point);
    }
    if (flat.length >= 2) return flat;
  }
  return asPoints;
}

/// Parses entity ids from a number, a list or a comma separated string.
List<int>? parseSelectionValue(Object? value) {
  if (value == null) return null;
  if (value is int) return [value];
  if (value is num) return [value.toInt()];
  if (value is String) {
    final ids = <int>[
      for (final part in value.split(RegExp(r'[,;\s]+')))
        if (int.tryParse(part.trim()) != null) int.parse(part.trim()),
    ];
    return ids.isEmpty ? null : ids;
  }
  if (value is List) {
    final ids = <int>[];
    for (final item in value) {
      if (item is num) {
        ids.add(item.toInt());
      } else if (item is String && int.tryParse(item.trim()) != null) {
        ids.add(int.parse(item.trim()));
      }
    }
    return ids.isEmpty ? null : ids;
  }
  return null;
}

/// Decodes one caller argument or prompt answer into the declared kind.
///
/// Accepts the tagged JSON wire form, a typed Dart value, the command-line
/// text form, and the raw shapes an AI tool call produces.
Object? decodeInputValue(Object? raw, InputDecl decl, {Vec2? base}) {
  if (raw == null) return null;
  if (raw is Map && raw['kind'] is String && decl.kind != InputKind.json) {
    final tagged = _decodeTagged(raw, decl);
    if (tagged != null) return tagged;
  }

  switch (decl.kind) {
    case InputKind.point:
      return parsePointValue(raw) ??
          (raw is String ? CoordinateParser.parse(raw, base: base) : null);
    case InputKind.points:
      final points = parsePointsValue(raw);
      return points.isEmpty ? null : points;
    case InputKind.distance:
    case InputKind.number:
      if (raw is num) return raw.toDouble();
      if (raw is String) return CoordinateParser.parseDistance(raw);
      return null;
    case InputKind.angle:
      if (raw is num) return raw.toDouble();
      if (raw is String) {
        final radians = CoordinateParser.parseAngle(raw);
        return radians == null ? null : radians * 180 / 3.141592653589793;
      }
      return null;
    case InputKind.integer:
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw.trim());
      return null;
    case InputKind.text:
      return raw is String ? raw : '$raw';
    case InputKind.keyword:
      final text = raw is String ? raw : '$raw';
      if (decl.options.isEmpty) return text;
      return _matchKeyword(text, decl.options);
    case InputKind.confirm:
      if (raw is bool) return raw;
      if (raw is String) {
        final normalized = raw.trim().toLowerCase();
        if (const {'y', 'yes', 'true', '1', 'on'}.contains(normalized)) {
          return true;
        }
        if (const {'n', 'no', 'false', '0', 'off'}.contains(normalized)) {
          return false;
        }
        if (const {'yes', 'no'}.contains(normalized)) return normalized == 'yes';
      }
      return null;
    case InputKind.selection:
      return parseSelectionValue(raw);
    case InputKind.entity:
      if (raw is num) return raw.toInt();
      if (raw is String) return int.tryParse(raw.trim());
      return null;
    case InputKind.window:
      if (raw is Bounds2) return raw;
      final points = parsePointsValue(raw);
      return points.length == 2
          ? Bounds2.fromCorners(points.first, points.last)
          : null;
    case InputKind.json:
      return raw;
  }
}

Object? _decodeTagged(Map raw, InputDecl decl) {  switch (raw['kind']) {
    case 'point':
      final x = raw['x'];
      final y = raw['y'];
      return x is num && y is num ? Vec2(x.toDouble(), y.toDouble()) : null;
    case 'points':
      return parsePointsValue(raw['points']);
    case 'text':
      final value = raw['value'];
      return value == null ? null : '$value';
    case 'number':
      final value = raw['value'];
      return value is num ? value.toDouble() : null;
    case 'boolean':
      final value = raw['value'];
      return value is bool ? value : null;
    case 'entity':
      final id = raw['id'];
      return id is num ? id.toInt() : null;
    case 'selection':
      return parseSelectionValue(raw['ids']);
    case 'json':
      return raw['value'];
  }
  return null;
}

/// Encodes a resolved value back into the tagged JSON wire form.
///
/// Scripts read `fancad.args`, and help output shows declared defaults; both
/// see the same `{kind, ...}` envelope a tool call sends.
Object? encodeInputValue(Object? value, InputDecl decl) {
  if (value == null) return null;
  switch (decl.kind) {
    case InputKind.point:
      final point = parsePointValue(value);
      return point == null
          ? null
          : {'kind': 'point', 'x': point.x, 'y': point.y};
    case InputKind.points:
    case InputKind.window:
      final points = value is Bounds2
          ? [Vec2(value.minX, value.minY), Vec2(value.maxX, value.maxY)]
          : parsePointsValue(value);
      return {
        'kind': 'points',
        'points': [
          for (final point in points) [point.x, point.y],
        ],
      };
    case InputKind.distance:
    case InputKind.number:
    case InputKind.angle:
      return value is num ? {'kind': 'number', 'value': value} : null;
    case InputKind.integer:
      return value is num ? {'kind': 'number', 'value': value.toInt()} : null;
    case InputKind.text:
    case InputKind.keyword:
      return {'kind': 'text', 'value': '$value'};
    case InputKind.confirm:
      return value is bool ? {'kind': 'boolean', 'value': value} : null;
    case InputKind.selection:
      final ids = parseSelectionValue(value);
      return ids == null ? null : {'kind': 'selection', 'ids': ids};
    case InputKind.entity:
      return value is num ? {'kind': 'entity', 'id': value.toInt()} : null;
    case InputKind.json:
      return {'kind': 'json', 'value': value};
  }
}

String? _matchKeyword(String input, List<String> options) {
  final normalized = input.trim().toLowerCase();
  if (normalized.isEmpty) return null;
  for (final option in options) {
    if (option.toLowerCase() == normalized) return option;
  }
  final matches = [
    for (final option in options)
      if (option.toLowerCase().startsWith(normalized)) option,
  ];
  return matches.length == 1 ? matches.first : null;
}
