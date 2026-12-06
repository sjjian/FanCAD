import 'package:fancad_core/fancad_core.dart';

import '../../../commands/edit/helpers.dart';

/// The selected objects as they will look once [matrix] is applied.
List<OverlayShape> ghostOf(
  CadDocument document,
  Iterable<int> ids,
  Mat3 matrix,
) => [
  for (final id in ids)
    if (document.entity(id) case final CadEntity entity)
      for (final shape in editOutline(document, entity))
        shape.transformed(matrix),
];
