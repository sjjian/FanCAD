import 'package:fancad_command/fancad_command.dart';

import '../command_host.dart';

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

  static List<CommandDefinition> all(CommandHost host) => [
    LayoutListCommand(),
    LayoutNewCommand(host),
    LayoutUpdateCommand(host),
    LayoutDeleteCommand(host),
    LayoutCopyCommand(host),
    LayoutOrderCommand(host),
    LayoutMviewCommand(),
    LayoutVpscaleCommand(host),
    LayoutVplockCommand(host),
    LayoutVponCommand(host),
    LayoutVplayerCommand(host),
    LayoutVpmaxCommand(host),
    LayoutVpminCommand(host),
    PrintExportCommand(host),
    XrefAttachCommand(host),
    XrefReloadCommand(host),
    XrefDetachCommand(host),
    XrefBindCommand(host),
    FileAuditCommand(host),
  ];
}
