import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart' show Charset, shiftJis, utf16;
import 'package:chinese_codec/chinese_codec.dart' show big5;
import 'package:gbk_codec/gbk_codec.dart';

const _dwgCodepages = <String>[
  'UTF-8',
  'US_ASCII',
  'ISO8859-1',
  'ISO8859-2',
  'ISO8859-3',
  'ISO8859-4',
  'ISO8859-5',
  'ISO8859-6',
  'ISO8859-7',
  'ISO8859-8',
  'ISO8859-9',
  'CP437',
  'CP850',
  'CP852',
  'CP855',
  'CP857',
  'CP860',
  'CP861',
  'CP863',
  'CP864',
  'CP865',
  'CP869',
  'CP932',
  'MACINTOSH',
  'BIG5',
  'CP949',
  'JOHAB',
  'CP866',
  'ANSI_1250',
  'ANSI_1251',
  'ANSI_1252',
  'GB2312',
  'ANSI_1253',
  'ANSI_1254',
  'ANSI_1255',
  'ANSI_1256',
  'ANSI_1257',
  'ANSI_874',
  'ANSI_932',
  'ANSI_936',
  'ANSI_949',
  'ANSI_950',
  'ANSI_1361',
  'UTF-16',
  'ANSI_1258',
];

/// Decodes a DWG/DXF byte string using the drawing's codepage.
///
/// DWG stores a numeric identifier into the legacy codepage table.
String decodeTextCodepage(Uint8List raw, int codepage) {
  if (codepage > 0 && codepage < _dwgCodepages.length) {
    return decodeNamedTextCodepage(raw, _dwgCodepages[codepage]);
  }
  try {
    return utf8.decode(raw);
  } on FormatException {
    // Not UTF-8, fall through to Latin-1.
  }
  return latin1.decode(raw);
}

String decodeNamedTextCodepage(Uint8List raw, String name) {
  final key = name.trim().toUpperCase().replaceAll('-', '_');
  if (const {'ANSI_936', 'CP936', 'GBK', 'GB2312'}.contains(key)) {
    try {
      return gbk_bytes.decode(raw);
    } on FormatException {
      return utf8.decode(raw, allowMalformed: true);
    }
  }
  final encoding = switch (key) {
    'UTF8' || 'UTF_8' => utf8,
    'UTF16' || 'UTF_16' => utf16,
    'ASCII' || 'US_ASCII' => ascii,
    'LATIN1' || 'ISO8859_1' || 'ISO_8859_1' => latin1,
    'BIG5' || 'CP950' || 'ANSI_950' => big5,
    'CP932' || 'ANSI_932' || 'SHIFT_JIS' => shiftJis,
    _ => Charset.getByName(
      key
          .toLowerCase()
          .replaceFirst('ansi_', 'windows-')
          .replaceFirst('iso8859_', 'iso-8859-')
          .replaceFirst('iso_8859_', 'iso-8859-'),
    ),
  };
  if (encoding == null) return decodeTextCodepage(raw, 0);
  try {
    return encoding.decode(raw);
  } on FormatException {
    return utf8.decode(raw, allowMalformed: true);
  }
}
