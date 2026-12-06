import 'package:fancad_command/fancad_command.dart';

/// Resolves typed text against an existing-name list.
///
/// Exact matches win, then prefixes, then substrings, so typing `PART` picks
/// `PART` before `PART-01`, and `P` highlights the first plausible name. The
/// caller decides what to do when nothing matches.
InputCandidate? matchInputCandidate(InputCandidates? source, String raw) {
  final needle = raw.trim().toLowerCase();
  if (source == null || needle.isEmpty) return null;
  final all = source.source();
  InputCandidate? prefix;
  InputCandidate? contains;
  for (final candidate in all) {
    final label = candidate.label.toLowerCase();
    final value = candidate.value.toLowerCase();
    if (label == needle || value == needle) return candidate;
    if (prefix == null &&
        (label.startsWith(needle) || value.startsWith(needle))) {
      prefix = candidate;
    } else if (contains == null &&
        (label.contains(needle) || value.contains(needle))) {
      contains = candidate;
    }
  }
  return prefix ?? contains;
}
