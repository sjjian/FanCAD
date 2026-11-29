import 'dart:convert';
import 'dart:typed_data';

import 'package:gbk_codec/gbk_codec.dart';

/// Decodes a DWG/DXF byte string using the drawing's codepage.
///
/// DWG stores the codepage as an integer: 39 is ANSI_936 (GBK), 30 is
/// ANSI_1252. Every other value falls back to UTF-8 when the bytes validate
/// and Latin-1 otherwise, which preserves the previous DWG behaviour.
String decodeTextCodepage(Uint8List raw, int codepage) {
  if (codepage == 39) {
    // The file header names ANSI_936, so every TV string is GBK, including
    // Greek and punctuation that are not in the CJK blocks.
    try {
      return gbk_bytes.decode(raw);
    } on FormatException {
      return latin1.decode(raw);
    }
  }
  try {
    return utf8.decode(raw);
  } on FormatException {
    // Not UTF-8, fall through to Latin-1.
  }
  return latin1.decode(raw);
}

/// Decodes a drawing byte string when no codepage was declared.
///
/// UTF-8 wins when valid. Otherwise GBK is used only when it actually yields
/// CJK characters, so a Latin-1 drawing with a few high bytes is not turned
/// into mojibake. Everything else falls back to Latin-1.
String decodeTextCodepageAuto(Uint8List raw) {
  try {
    return utf8.decode(raw);
  } on FormatException {
    // Try the ANSI_936 case next.
  }
  try {
    final text = gbk_bytes.decode(raw);
    if (text.runes.any(_isCjk)) return text;
  } on FormatException {
    // Not GBK either; Latin-1 always decodes.
  }
  return latin1.decode(raw);
}

bool _isCjk(int rune) =>
    (rune >= 0x2E80 && rune <= 0x9FFF) ||
    (rune >= 0xAC00 && rune <= 0xD7AF) ||
    (rune >= 0xF900 && rune <= 0xFAFF) ||
    (rune >= 0xFE30 && rune <= 0xFE4F) ||
    (rune >= 0xFF00 && rune <= 0xFFEF) ||
    (rune >= 0x20000 && rune <= 0x2FA1F);
