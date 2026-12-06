import 'package:fancad_command/fancad_command.dart';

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

  static List<CommandDefinition> all() => [
    LayoutListCommand(),
    LayoutNewCommand(),
    LayoutUpdateCommand(),
    LayoutDeleteCommand(),
    LayoutCopyCommand(),
    LayoutOrderCommand(),
    LayoutMviewCommand(),
    LayoutVpscaleCommand(),
    LayoutVplockCommand(),
    LayoutVponCommand(),
    LayoutVplayerCommand(),
    LayoutVpmaxCommand(),
    LayoutVpminCommand(),
    PrintExportCommand(),
    XrefAttachCommand(),
    XrefReloadCommand(),
    XrefDetachCommand(),
    XrefBindCommand(),
    FileAuditCommand(),
  ];
}
