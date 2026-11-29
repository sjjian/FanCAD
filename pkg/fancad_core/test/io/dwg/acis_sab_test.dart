import 'dart:typed_data';

import 'package:fancad_core/src/io/acis_sat.dart';
import 'package:fancad_core/src/io/dwg/acis_sab.dart';
import 'package:test/test.dart';

/// A minimal SAB writer for tests: each record is a list of tokens.
///
/// A [String] is an identifier, an [int] a reference (`$n`), a [double] a
/// double and a [_LongString] the tag-18 form ACIS uses for transform
/// matrices.
Uint8List _sab(List<List<Object>> records) {
  final bytes = <int>[];
  void rc(int v) => bytes.add(v & 0xff);
  void rs(int v) {
    bytes.add(v & 0xff);
    bytes.add((v >> 8) & 0xff);
  }

  void rl(int v) {
    rs(v & 0xffff);
    rs((v >> 16) & 0xffff);
  }

  void rd(double v) {
    final data = ByteData(8)..setFloat64(0, v, Endian.little);
    bytes.addAll(data.buffer.asUint8List());
  }

  void tagged(String text) {
    rc(13);
    rc(text.length);
    bytes.addAll(text.codeUnits);
  }

  bytes.addAll('ACIS BinaryFile'.codeUnits);
  rl(20800);
  rl(records.length);
  rl(1);
  rl(0);
  tagged('product');
  tagged('208.0');
  tagged('date');
  rc(0);
  rd(0);
  rc(0);
  rd(0);
  rc(0);
  rd(0);

  for (final record in records) {
    for (final token in record) {
      switch (token) {
        case final String name:
          tagged(name);
        case final int ref:
          rc(12);
          rl(ref);
        case final double number:
          rc(6);
          rd(number);
        case final _LongString text:
          rc(18);
          rl(text.value.length);
          bytes.addAll(text.value.codeUnits);
      }
    }
    rc(17); // end of record
  }
  rc(13);
  rc(0); // end of stream
  return Uint8List.fromList(bytes);
}

final class _LongString {
  const _LongString(this.value);

  final String value;
}

/// A unit square with a body `transform` record carrying a translation.
List<List<Object>> _squareRecords(double tx, double ty) => [
  <Object>[r'body', -1, 1, -1, -1],
  <Object>[
    r'transform',
    -1,
    -1,
    _LongString('1 0 0 0 1 0 0 0 1 $tx $ty 0 1'),
  ],
  <Object>[r'loop', -1, -1, -1, 3],
  for (var i = 0; i < 4; i++)
    <Object>[r'coedge', -1, -1, -1, 3 + (i + 1) % 4, -1, -1, 7 + i],
  for (var i = 0; i < 4; i++)
    <Object>[r'edge', -1, -1, -1, 11 + i, 11 + (i + 1) % 4, -1, -1],
  for (var i = 0; i < 4; i++) <Object>[r'vertex', -1, -1, -1, 15 + i],
  <Object>[r'point', -1, -1, 0.0, 0.0, 0.0],
  <Object>[r'point', -1, -1, 10.0, 0.0, 0.0],
  <Object>[r'point', -1, -1, 10.0, 10.0, 0.0],
  <Object>[r'point', -1, -1, 0.0, 10.0, 0.0],
];

void main() {
  test('sabToSat1 reads tag 18 long transform strings', () {
    final sat = sabToSat1(
      _sab([
        [r'transform', _LongString('1 0 0 1 0 0')],
        for (var i = 0; i < 4; i++) <Object>[r'point', 0.0, 0.0, 0.0],
      ]),
    );
    expect(sat, isNotNull);
    expect(sat, contains('transform 1 0 0 1 0 0'));
  });

  test('SAB reader applies the body transform string', () {
    final geometry = readAcisSabRegion(_sab(_squareRecords(25, -40)));
    expect(geometry, isNotNull);
    expect(geometry!.components, hasLength(1));
    expect(geometry.bounds.minX, closeTo(25, 1e-6));
    expect(geometry.bounds.minY, closeTo(-40, 1e-6));
    expect(geometry.bounds.maxX, closeTo(35, 1e-6));
    expect(geometry.bounds.maxY, closeTo(-30, 1e-6));
    expect(geometry.signedArea, closeTo(100, 1e-6));
  });
}
