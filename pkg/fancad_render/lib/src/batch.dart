import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fancad_core/fancad_core.dart';
import 'package:meta/meta.dart';

import 'device_space.dart';

/// A growable `Float32List`.
///
/// The renderer's inner loop appends screen coordinates a few at a time and
/// then hands the whole thing to `Canvas.drawRawPoints`, which wants a
/// `Float32List`. A `List<double>` would allocate a box per coordinate, and
/// `Float32List.fromList` at the end would copy everything twice.
class Float32Buffer {
  Float32Buffer([int initialCapacity = 1024])
    : _data = Float32List(initialCapacity);

  Float32List _data;
  int _length = 0;

  int get length => _length;
  bool get isEmpty => _length == 0;
  bool get isNotEmpty => !isEmpty;

  /// A view of the filled region. Valid until the next append.
  Float32List get view => Float32List.sublistView(_data, 0, _length);

  /// A mutable view of the filled region.
  ///
  /// A retained batch reorders its segments into a spatial grid at build time,
  /// so the painter can later draw one cell without copying.
  Float32List get writable => Float32List.sublistView(_data, 0, _length);

  void add2(double x, double y) {
    _ensure(2);
    _data[_length++] = x;
    _data[_length++] = y;
  }

  void add4(double x0, double y0, double x1, double y1) {
    _ensure(4);
    _data[_length++] = x0;
    _data[_length++] = y0;
    _data[_length++] = x1;
    _data[_length++] = y1;
  }

  void clear() => _length = 0;

  void _ensure(int extra) {
    if (_length + extra <= _data.length) return;
    var capacity = _data.isEmpty ? 1024 : _data.length;
    while (capacity < _length + extra) {
      capacity *= 2;
    }
    final grown = Float32List(capacity)..setRange(0, _length, _data);
    _data = grown;
  }
}

/// The identity of a draw call: primitives sharing one of these are merged.
///
/// [strokeWidth] is in physical pixels, and 0 is the hairline sentinel — the
/// thinnest solid line the display has, which the painter draws as exactly one
/// physical pixel. A 0.18 mm and a 0.20 mm pen are both that line at most zoom
/// levels, and merging them removes a draw call for free.
///
/// [order] is the drawing-order bucket, so geometry that has to sit on top of
/// other geometry cannot be merged underneath it.
@immutable
class BatchKey {
  const BatchKey(this.color, this.strokeWidth, {this.order = 0});

  final ui.Color color;
  final double strokeWidth;
  final int order;

  @override
  bool operator ==(Object other) =>
      other is BatchKey &&
      other.color == color &&
      other.strokeWidth == strokeWidth &&
      other.order == order;

  @override
  int get hashCode => Object.hash(color, strokeWidth, order);

  @override
  String toString() =>
      'BatchKey(#${color.toARGB32().toRadixString(16)}, $strokeWidth'
      '${order == 0 ? '' : ', order $order'})';
}

/// Reusable buffers for [LineBatch.removeOverlaps].
///
/// A sheet set has one batch per colour and width, and a fresh hash table per
/// batch per build was twelve milliseconds of a 200,000 segment rebuild. The
/// buffers only grow, and a build is single-threaded, so one of these on the
/// builder serves every batch.
class BatchScratch {
  Int32List keys = Int32List(0);
  Int32List table = Int32List(0);
}

/// Line segments in physical pixels, sharing one colour and width.
class LineBatch {
  LineBatch(this.key);

  final BatchKey key;
  final Float32Buffer vertices = Float32Buffer();

  int get segmentCount => vertices.length ~/ 4;
  bool get isEmpty => vertices.isEmpty;

  /// Marks a [removeOverlaps] key as a pixel cell rather than two endpoints.
  static const int _pixelKey = -0x80000000;

  /// Drops segments that coincide with one already in the batch, to an eighth
  /// of a physical pixel and in either direction. A segment shorter than a
  /// pixel only marks the pixel it sits in, so one per pixel is kept.
  ///
  /// Sheet sets overlay the same outline many times over (a border in every
  /// sheet block, a hatch boundary on its polyline), alignment snaps close
  /// parallels onto the same pixel row, and a zoomed-out glyph or hatch is a
  /// cloud of sub-pixel strokes. Overlapping copies paint the same pixels, and
  /// anti-aliased edges drawn twice only get darker.
  void removeOverlaps([BatchScratch? scratch]) {
    final count = segmentCount;
    if (count < 2) return;
    final xy = vertices._data;
    var keys = scratch?.keys ?? Int32List(0);
    if (keys.length < count * 4) keys = Int32List(count * 4);
    var capacity = 1;
    while (capacity < count * 2) {
      capacity <<= 1;
    }
    var table = scratch?.table ?? Int32List(0);
    if (table.length < capacity) table = Int32List(capacity);
    table.fillRange(0, capacity, -1);
    if (scratch != null) {
      scratch
        ..keys = keys
        ..table = table;
    }
    final mask = capacity - 1;
    var kept = 0;
    for (var s = 0; s < count; s++) {
      final o = s * 4;
      final dx = xy[o + 2] - xy[o], dy = xy[o + 3] - xy[o + 1];
      int ax, ay, bx, by;
      if (dx * dx + dy * dy < 1) {
        ax = ((xy[o] + xy[o + 2]) * 0.5).floor();
        ay = ((xy[o + 1] + xy[o + 3]) * 0.5).floor();
        bx = by = _pixelKey;
      } else {
        ax = (xy[o] * 8).round();
        ay = (xy[o + 1] * 8).round();
        bx = (xy[o + 2] * 8).round();
        by = (xy[o + 3] * 8).round();
        if (ax > bx || (ax == bx && ay > by)) {
          (ax, ay, bx, by) = (bx, by, ax, ay);
        }
      }
      var slot = Object.hash(ax, ay, bx, by) & mask;
      var duplicate = false;
      while (true) {
        final other = table[slot];
        if (other < 0) break;
        final k = other * 4;
        if (keys[k] == ax &&
            keys[k + 1] == ay &&
            keys[k + 2] == bx &&
            keys[k + 3] == by) {
          duplicate = true;
          break;
        }
        slot = (slot + 1) & mask;
      }
      if (duplicate) continue;
      table[slot] = kept;
      final k = kept * 4;
      keys[k] = ax;
      keys[k + 1] = ay;
      keys[k + 2] = bx;
      keys[k + 3] = by;
      if (kept != s) {
        xy[k] = xy[o];
        xy[k + 1] = xy[o + 1];
        xy[k + 2] = xy[o + 2];
        xy[k + 3] = xy[o + 3];
      }
      kept++;
    }
    vertices._length = kept * 4;
  }
}

/// Point markers in physical pixels, sharing one colour and size.
class PointBatch {
  PointBatch(this.key);

  final BatchKey key;
  final Float32Buffer vertices = Float32Buffer();

  int get pointCount => vertices.length ~/ 2;
  bool get isEmpty => vertices.isEmpty;
}

/// A text run ready to paint, in physical pixels.
@immutable
class TextItem {
  const TextItem({
    required this.text,
    required this.origin,
    required this.pixelHeight,
    required this.rotation,
    required this.color,
    required this.hAlign,
    required this.vAlign,
    this.wrapWidth = 0,
    this.isMultiline = false,
    this.widthFactor = 1,
    this.obliqueAngle = 0,
    this.tracking = 1,
    this.fontFamily = '',
    this.boxAnchor = false,
    this.backwards = false,
    this.upsideDown = false,
    this.underline = false,
    this.overline = false,
    this.strike = false,
    this.order = 0,
  });

  factory TextItem.project(
    TextGeometry geometry,
    PixelSpace pixels, {
    required ui.Color color,
    required String fontFamily,
    int order = 0,
  }) => TextItem(
    text: geometry.text,
    origin: pixels.offsetOf(geometry.origin),
    pixelHeight: geometry.height * pixels.scale,
    rotation: -geometry.rotation,
    color: color,
    hAlign: geometry.hAlign.index,
    vAlign: geometry.vAlign.index,
    wrapWidth: geometry.rectangleWidth * pixels.scale,
    isMultiline: geometry.isMultiline,
    widthFactor: geometry.widthFactor,
    obliqueAngle: geometry.obliqueAngle,
    tracking: geometry.tracking,
    fontFamily: fontFamily,
    boxAnchor: geometry.anchor == TextAnchor.box,
    backwards: geometry.backwards,
    upsideDown: geometry.upsideDown,
    underline: geometry.underline,
    overline: geometry.overline,
    strike: geometry.strike,
    order: order,
  );

  final String text;
  final ui.Offset origin;

  /// Drawing-order bucket, matching [BatchKey.order].
  final int order;

  /// Cap height in physical pixels, already scaled by the viewport.
  final double pixelHeight;

  /// Clockwise screen rotation in radians, already Y-flipped.
  final double rotation;
  final ui.Color color;
  final int hAlign;
  final int vAlign;
  final double wrapWidth;
  final bool isMultiline;
  final double widthFactor;
  final double obliqueAngle;
  final double tracking;

  /// Resolved system face. Empty means the painter's fallback family.
  final String fontFamily;

  /// True for MTEXT: [origin] is a box attachment, not a TEXT baseline.
  final bool boxAnchor;
  final bool backwards;
  final bool upsideDown;
  final bool underline;
  final bool overline;
  final bool strike;
}
