import 'package:fancad_command/fancad_command.dart';
import 'package:meta/meta.dart';

/// A callable capability. Not a CAD verb — commands become these via a provider.
@immutable
class Operation {
  const Operation({
    required this.id,
    required this.group,
    required this.title,
    required this.execute,
    this.groupTitle = '',
    this.description = '',
    this.params = const [],
    this.aliases = const [],
    this.risk = CommandRisk.edit,
    this.riskOf,
  });

  /// Dotted id, for example `draw.line` or `session.supply`.
  final String id;

  /// First path segment, used by `list` / `help` with no further id.
  final String group;

  /// Human group label, usually the command category.
  final String groupTitle;

  final String title;
  final String description;
  final List<CommandParam> params;
  final List<String> aliases;
  final CommandRisk risk;

  /// Risk for one call, when arguments can raise it above [risk].
  final CommandRisk Function(Map<String, Object?> args)? riskOf;
  final Future<Map<String, Object?>> Function(
    Map<String, Object?> args, {
    String? tab,
  })
  execute;

  CommandRisk riskFor(Map<String, Object?> args) => riskOf?.call(args) ?? risk;

  /// JSON Schema for [params], the same shape a command already advertised.
  Map<String, Object?> schema() => {
    'type': 'object',
    'properties': {
      for (final param in params)
        if (param.name case final name?) name: param.toJsonSchema(),
    },
    'required': [
      for (final param in params)
        if (param.required) ?param.name,
    ],
  };

  Map<String, Object?> summaryJson() => {
    'id': id,
    'title': title,
    if (description.isNotEmpty) 'description': _oneLine(description),
    'risk': risk.name,
  };

  Map<String, Object?> helpJson() => {
    'id': id,
    'title': title,
    'group': group,
    if (description.isNotEmpty) 'description': description,
    if (aliases.isNotEmpty) 'aliases': aliases,
    'risk': risk.name,
    'params': [
      for (final param in params)
        if (param.name != null)
          {
            'name': param.name,
            'type': param.type.name,
            'required': param.required,
            if (param.description.isNotEmpty) 'description': param.description,
            if (param.schemaOptions.isNotEmpty) 'options': param.schemaOptions,
          },
    ],
  };
}

/// The first dotted segment, so `draw.line` and `draw` share a group.
String groupOf(String id) {
  final trimmed = id.trim();
  final dot = trimmed.indexOf('.');
  return dot <= 0 ? trimmed : trimmed.substring(0, dot);
}

String _oneLine(String text) {
  final line = text.split('\n').first.trim();
  return line.length <= 140 ? line : '${line.substring(0, 137)}...';
}

/// Supplies operations that can appear and disappear (saved extensions, host tools).
abstract class OperationProvider {
  Iterable<Operation> operations();
}
