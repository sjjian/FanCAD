import 'dart:io';

/// Writes [bytes] to [path] through a sibling temporary file.
///
/// A crash or a disk-full error while writing a drawing used to truncate the
/// previous file. The temporary file lives in the same directory so the final
/// rename stays on one filesystem, and it is removed when the write fails.
Future<void> writeBytesAtomically(String path, List<int> bytes) async {
  final target = File(path);
  await target.parent.create(recursive: true);
  final temp = File('$path.${DateTime.now().microsecondsSinceEpoch}.tmp');
  try {
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(path);
  } catch (_) {
    if (temp.existsSync()) {
      try {
        temp.deleteSync();
      } catch (_) {
        // The write error is the useful one; cleanup is best effort.
      }
    }
    rethrow;
  }
}
