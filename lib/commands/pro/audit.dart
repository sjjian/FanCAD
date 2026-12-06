import 'dart:io';

import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';

import '../command.dart';

const _spec = CommandSpec(
  id: 'file.audit',
  title: 'Fidelity Audit',
  category: 'File',
  description:
      'Writes the drawing to a temp DXF and reports anything a round trip '
      'would lose.',
  inputs: [],
);

class FileAuditCommand extends Command {
  const FileAuditCommand(CommandHost host) : super(host: host);

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(DocumentSession session, CommandParams run) async {
    final dir = Directory.systemTemp.createTempSync('fancad_audit');
    final path = '${dir.path}/audit.dxf';
    try {
      final report = await shell.drawingFiles.audit(
        path,
        session.document,
      );
      return CommandResult.ok(message: report.summary, data: report.toJson());
    } finally {
      dir.deleteSync(recursive: true);
    }
  }
}
