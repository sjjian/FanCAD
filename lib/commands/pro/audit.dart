import 'dart:io';

import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';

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
  const FileAuditCommand();

  @override
  CommandSpec get spec => _spec;

  @override
  CommandRisk get risk => CommandRisk.readOnly;

  @override
  Future<CommandResult> execute(CommandRun run, CommandContext context) async {
    final dir = Directory.systemTemp.createTempSync('fancad_audit');
    final path = '${dir.path}/audit.dxf';
    try {
      final report = await context.drawing.drawingFiles.audit(
        path,
        context.document,
      );
      return CommandResult.ok(message: report.summary, data: report.toJson());
    } finally {
      dir.deleteSync(recursive: true);
    }
  }
}
