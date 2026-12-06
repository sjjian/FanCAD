import 'package:fancad_command_runtime/fancad_command.dart';

import 'attach.dart';
import 'audit.dart';
import 'bind.dart';
import 'copy.dart';
import 'delete.dart';
import 'detach.dart';
import 'export.dart';
import 'list.dart';
import 'mview.dart';
import 'new.dart';
import 'order.dart';
import 'reload.dart';
import 'update.dart';
import 'vplayer.dart';
import 'vplock.dart';
import 'vpmax.dart';
import 'vpmin.dart';
import 'vpon.dart';
import 'vpscale.dart';

/// Layout, print, xref and fidelity commands.
class ProCommands {
  const ProCommands._();

  static List<CommandDescriptor> all() => [
    LayoutListCommand().toDescriptor(),
    LayoutNewCommand().toDescriptor(),
    LayoutUpdateCommand().toDescriptor(),
    LayoutDeleteCommand().toDescriptor(),
    LayoutCopyCommand().toDescriptor(),
    LayoutOrderCommand().toDescriptor(),
    LayoutMviewCommand().toDescriptor(),
    LayoutVpscaleCommand().toDescriptor(),
    LayoutVplockCommand().toDescriptor(),
    LayoutVponCommand().toDescriptor(),
    LayoutVplayerCommand().toDescriptor(),
    LayoutVpmaxCommand().toDescriptor(),
    LayoutVpminCommand().toDescriptor(),
    PrintExportCommand().toDescriptor(),
    XrefAttachCommand().toDescriptor(),
    XrefReloadCommand().toDescriptor(),
    XrefDetachCommand().toDescriptor(),
    XrefBindCommand().toDescriptor(),
    FileAuditCommand().toDescriptor(),
  ];
}
