import 'dart:math' as math;

import '../../geometry/matrix.dart';
import '../../geometry/vector.dart';
import '../../model/entity/entity.dart';

/// Reads the ASM 223 record dialect used by current AutoCAD REGIONs.
///
/// The older SAT1 parser in `acis_sat.dart` cannot read this: ASM records are
/// `$-1 $next $prev ...` reference lists. The indices used here were derived
/// from an `example_2000.dwg` REGION:
///   loop   refs[2] = first coedge
///   coedge refs[1] = next coedge, refs[4] = edge
///   edge   refs[1] = start vertex, refs[2] = end vertex, refs[4] = curve
///   vertex refs.last = point
///
/// `straight-curve` edges and `ellipse-curve` edges both carry the plane or
/// axis data the loop needs; any other curve record falls back to the chord
/// between its vertices.
List<RegionLoop>? readAcisAsmLoopText(String sat) {
  if (sat.isEmpty) return null;
  final lines = sat.split('\n');
  // The header is two lines in some ACIS writers and three in others; start
  // at the `body` record instead of counting.
  final bodyIndex = lines.indexWhere((line) => line.startsWith('body '));
  if (bodyIndex < 0) return null;
  final body = lines.skip(bodyIndex).join('\n');
  final records = <_Rec>[];
  for (final chunk in body.split('#')) {
    final rec = _Rec.parse(chunk);
    if (rec != null && rec.kind.isNotEmpty) records.add(rec);
  }
  if (records.isEmpty) return null;

  // ACIS writes the body placement into a `transform` record, the same way
  // `AcisSatReader` reads it. A moved REGION would otherwise be decoded at its
  // modelling origin.
  final transforms = <Mat3>[
    for (final record in records)
      if (record.kind == 'T') ?_bodyTransform(record),
  ];
  final single = transforms.length == 1 ? transforms.first : null;
  var currentTransform = const Mat3.identity();

  final loops = <RegionLoop>[];
  final used = List<bool>.filled(records.length, false);
  for (var i = 0; i < records.length; i++) {
    final loop = records[i];
    if (loop.kind == 'T') {
      currentTransform = _bodyTransform(loop) ?? const Mat3.identity();
      continue;
    }
    if (loop.kind != 'L') continue;
    var start = -1;
    for (final ref in loop.refs) {
      if (ref >= 0 && ref < records.length && records[ref].kind == 'C') {
        start = ref;
        break;
      }
    }
    if (start < 0 || used[start]) continue;

    final curves = <RegionCurve>[];
    var current = start;
    var steps = 0;
    while (steps++ < records.length) {
      final coedge = records[current];
      if (coedge.kind != 'C' || used[current]) break;
      used[current] = true;
      final edge = coedge.refs.length > 4 ? coedge.refs[4] : -1;
      _emitEdge(curves, records, edge, coedge.reversed);
      final next = coedge.refs.length > 1 ? coedge.refs[1] : -1;
      if (next == start) break;
      if (next < 0 || next >= records.length) break;
      current = next;
    }
    _finishLoop(curves, loops, single ?? currentTransform);
  }

  if (loops.isEmpty) {
    for (var i = 0; i < records.length; i++) {
      if (records[i].kind != 'E') continue;
      final curves = <RegionCurve>[];
      _emitEdge(curves, records, i, false);
      _finishLoop(curves, loops, single ?? const Mat3.identity());
    }
  }
  return loops.isEmpty ? null : loops;
}

void _finishLoop(
  List<RegionCurve> curves,
  List<RegionLoop> loops,
  Mat3 placement,
) {
  final kept = [
    for (final curve in curves)
      if (curve is! RegionLine ||
          (curve.start - curve.end).lengthSquared > 1e-20)
        curve,
  ];
  if (kept.isEmpty) return;
  // One closed edge is a full circle: a loop does not need several curves.
  if (kept.length == 1 && !kept.single.isClosed) return;
  final last = kept.last.end;
  final first = kept.first.start;
  if ((last - first).lengthSquared > 1e-20) {
    kept.add(RegionLine(start: last, end: first));
  }
  final loop = RegionLoop(kept);
  loops.add(placement.isIdentity ? loop : loop.transformed(placement));
}

void _emitEdge(
  List<RegionCurve> out,
  List<_Rec> records,
  int edgeIndex,
  bool reversed,
) {
  if (edgeIndex < 0 || edgeIndex >= records.length) return;
  final edge = records[edgeIndex];
  if (edge.kind != 'E' || edge.refs.length < 5) return;
  var startVertex = edge.refs[1];
  var endVertex = edge.refs[2];
  if (reversed) {
    final swap = startVertex;
    startVertex = endVertex;
    endVertex = swap;
  }
  final start = _vertexXY(records, startVertex);
  final end = _vertexXY(records, endVertex);
  if (start == null || end == null) return;

  final curveIndex = edge.refs[4];
  if (curveIndex >= 0 && curveIndex < records.length) {
    final curve = records[curveIndex];
    if (curve.kind == 'O') {
      final arc = _conicArc(curve, edge, start, end);
      if (arc != null) {
        out.add(arc);
        return;
      }
    }
  }
  out.add(RegionLine(start: start, end: end));
}

/// Builds a conic edge from an `ellipse-curve` record.
///
/// The record carries the centre, the plane normal, the major-axis vector and
/// the minor/major ratio. Current writers append the edge range to the curve
/// (`F 0 F 3.1149`), older ones keep it on the `edge` record, and an `I I`
/// pair marks the full ellipse: the edge's vertices then select the arc, the
/// same way they cut an infinite `straight-curve`.
RegionConicArc? _conicArc(_Rec curve, _Rec edge, Vec2 start, Vec2 end) {
  final c = curve.nums;
  if (c.length < 10) return null;
  final center = Vec2(c[0], c[1]);
  final nx = c[3], ny = c[4], nz = c[5];
  final mx = c[6], my = c[7], mz = c[8];
  final ratio = c[9];
  final u = Vec2(mx, my);
  final vx = ny * mz - nz * my;
  final vy = nz * mx - nx * mz;
  final mlen = math.sqrt(mx * mx + my * my + mz * mz);
  final vlen = math.sqrt(vx * vx + vy * vy);
  if (mlen < 1e-20 || vlen < 1e-20) return null;
  final scale = (mlen * ratio) / vlen;
  final v = Vec2(vx * scale, vy * scale);

  RegionConicArc arcAt(double from, double sweep) => RegionConicArc(
    center: center,
    u: u,
    v: v,
    startParameter: from,
    sweep: sweep,
  );

  final double? from;
  final double? to;
  if (c.length >= 12) {
    from = c[10];
    to = c[11];
  } else if (edge.nums.length >= 2) {
    from = edge.nums[0];
    to = edge.nums[1];
  } else {
    from = null;
    to = null;
  }

  if (from == null || to == null) {
    final probe = arcAt(0, math.pi * 2);
    final startParameter = probe.parameterOf(start);
    final endParameter = probe.parameterOf(end);
    if (startParameter == null || endParameter == null) return null;
    var sweep = endParameter - startParameter;
    if (sweep.abs() < 1e-12) sweep = math.pi * 2;
    return arcAt(startParameter, sweep);
  }

  final sweep = from == to ? math.pi * 2 : to - from;
  final arc = arcAt(from, sweep);
  // The stored range can run opposite to the edge's vertices; orient by
  // whichever end lands on the edge's start point.
  if ((arc.start - end).lengthSquared < (arc.start - start).lengthSquared) {
    return arcAt(to, -sweep);
  }
  return arc;
}

/// The affine placement in an ACIS `transform` record, or null.
///
/// The twelve numbers are a row-major 3x3 followed by the translation; the
/// trailing scale and the `no_rotate …` flags do not affect the mapping.
Mat3? _bodyTransform(_Rec record) {
  if (record.kind != 'T' || record.nums.length < 11) return null;
  final n = record.nums;
  final matrix = Mat3(n[0], n[3], n[1], n[4], n[9], n[10]);
  return matrix.isIdentity ? null : matrix;
}

Vec2? _vertexXY(List<_Rec> records, int vertexIndex) {
  if (vertexIndex < 0 || vertexIndex >= records.length) return null;
  final vertex = records[vertexIndex];
  if (vertex.kind != 'V' || vertex.refs.isEmpty) return null;
  final pointIndex = vertex.refs.last;
  if (pointIndex < 0 || pointIndex >= records.length) return null;
  final point = records[pointIndex];
  if (point.kind != 'P' || point.nums.length < 3) return null;
  return Vec2(
    point.nums[point.nums.length - 3],
    point.nums[point.nums.length - 2],
  );
}

final class _Rec {
  _Rec(this.kind, this.refs, this.nums, this.reversed);

  final String kind;
  final List<int> refs;
  final List<double> nums;
  final bool reversed;

  static _Rec? parse(String chunk) {
    final text = chunk.trim();
    if (text.isEmpty) return null;
    final tokens = text.split(RegExp(r'\s+'));
    final name = tokens.first.toLowerCase();
    final kind = switch (name) {
      'loop' => 'L',
      'coedge' => 'C',
      'edge' => 'E',
      'vertex' => 'V',
      'point' => 'P',
      'ellipse' || 'ellipse-curve' => 'O',
      'straight-curve' => 'S',
      'transform' => 'T',
      _ => name.isEmpty ? '' : name[0].toUpperCase(),
    };
    final refs = <int>[];
    final nums = <double>[];
    var reversed = false;
    final senseWords = name == 'coedge' || name == 'edge';
    for (final token in tokens.skip(1)) {
      if (token.startsWith(r'$')) {
        final value = int.tryParse(token.substring(1));
        if (value != null) refs.add(value);
      } else if (token == 'I' || token == 'reversed') {
        reversed = true;
      } else if (token == 'F' || token == 'forward') {
        reversed = false;
      } else if (senseWords && (token == '0' || token == '1')) {
        // Older ASM writers spell the coedge/edge sense as a number; it is
        // not a geometry value and must not leak into `nums`.
        reversed = token == '1';
      } else {
        final value = double.tryParse(token);
        if (value != null) nums.add(value);
      }
    }
    return _Rec(kind, refs, nums, reversed);
  }
}
