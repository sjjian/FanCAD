import 'package:fancad_command/fancad_command.dart';

import 'isolate.dart';
import 'layer_delete.dart';
import 'layer_isolate.dart';
import 'layer_new.dart';
import 'layer_set_current.dart';
import 'layer_show_all.dart';
import 'layer_toggle_lock.dart';
import 'layer_toggle_visible.dart';
import 'layer_update.dart';
import 'preferences.dart';
import 'regen.dart';
import 'select_all.dart';
import 'select_query.dart';
import 'select_set.dart';
import 'unisolate.dart';
import 'units.dart';
import 'zoom.dart';
import 'zoom_extents.dart';
import 'zoom_selected.dart';
import 'zoom_window.dart';

/// View, selection and layer commands.
///
/// These are the commands that change what you are looking at rather than what
/// is in the drawing, so none of them opens a transaction and none of them is
/// undoable — which is exactly the behaviour a user expects from ZOOM.
class ViewCommands {
  const ViewCommands._();

  static List<CommandDescriptor> all() => [
    WorkbenchPreferencesCommand().toDescriptor(),
    ViewZoomExtentsCommand().toDescriptor(),
    ViewZoomWindowCommand().toDescriptor(),
    ViewZoomInCommand().toDescriptor(),
    ViewZoomOutCommand().toDescriptor(),
    ViewZoomSelectedCommand().toDescriptor(),
    ViewRegenCommand().toDescriptor(),
    ViewUnitsCommand().toDescriptor(),
    SelectAllCommand().toDescriptor(),
    SelectNoneCommand().toDescriptor(),
    SelectSetCommand().toDescriptor(),
    SelectQueryCommand().toDescriptor(),
    ViewIsolateObjectsCommand().toDescriptor(),
    ViewHideObjectsCommand().toDescriptor(),
    ViewUnisolateObjectsCommand().toDescriptor(),
    LayerNewCommand().toDescriptor(),
    LayerUpdateCommand().toDescriptor(),
    LayerSetCurrentCommand().toDescriptor(),
    LayerToggleVisibleCommand().toDescriptor(),
    LayerIsolateCommand().toDescriptor(),
    LayerShowAllCommand().toDescriptor(),
    LayerToggleLockCommand().toDescriptor(),
    LayerDeleteCommand().toDescriptor(),
  ];
}
