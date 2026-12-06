import 'package:fancad_command/fancad_command.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'command_session.freezed.dart';

/// Where one drawing tab's command session is.
enum CommandSessionPhase { idle, collecting, executing, done }

/// The declarative state every screen surface renders.
///
/// [current] is the only input being asked for. The hub, guide and canvas all
/// read it; none of them owns a second prompt or interaction state.
@freezed
abstract class CommandSessionModel with _$CommandSessionModel {
  const factory CommandSessionModel({
    @Default(CommandSessionPhase.idle) CommandSessionPhase phase,
    String? commandId,
    CommandParams? values,
    InputDecl? current,
    CommandResult? result,
  }) = _CommandSessionModel;
}
