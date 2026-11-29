import 'dart:convert';
import 'dart:typed_data';

import 'r2000_empty_template.dart';

/// R2000 DWG writer entry points.
///
/// The writer re-encodes the header and assembles a fresh container from the
/// seed object library.
final class R2000Writer {
  const R2000Writer();

  /// The seed object library: a valid empty drawing whose objects the
  /// writer reuses. The container is rebuilt by the appender.
  Uint8List writeEmptyTemplate() => base64Decode(r2000EmptyTemplateBase64);
}
