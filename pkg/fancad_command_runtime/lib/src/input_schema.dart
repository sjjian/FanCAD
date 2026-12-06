import 'package:fancad_command_v2/fancad_command_v2.dart';

/// Builds the JSON Schema for one declared input.
///
/// Every input uses the same envelope: `kind` selects the value variant and the
/// remaining field carries the value. Keeping the envelope here means a
/// command's schema and the value the command receives cannot drift apart.
Map<String, Object?> inputSchemaOf(InputDecl input) => {
  'description': input.description.isEmpty ? input.name : input.description,
  ..._schemaFieldsOf(input),
};

/// JSON Schema object for a whole input list.
Map<String, Object?> inputSchemaFor(Iterable<InputDecl> inputs) => {
  'type': 'object',
  'properties': {
    for (final input in inputs) input.name: inputSchemaOf(input),
  },
  'required': [
    for (final input in inputs)
      if (input.required) input.name,
  ],
};

/// Parameter rows used by descriptor JSON and help output.
List<Map<String, Object?>> inputRowsFor(Iterable<InputDecl> inputs) => [
  for (final input in inputs)
    {
      'name': input.name,
      'type': input.kind.name,
      'required': input.required,
      if (input.description.isNotEmpty) 'description': input.description,
      if (input.options.isNotEmpty) 'options': input.options,
    },
];

Map<String, Object?> _schemaFieldsOf(InputDecl input) => switch (input.kind) {
  InputKind.point => _tag(
    'point',
    required: ['x', 'y'],
    fields: {
      'x': {'type': 'number'},
      'y': {'type': 'number'},
    },
  ),
  InputKind.points => _tag(
    'points',
    required: ['points'],
    fields: {
      'points': {
        'type': 'array',
        'minItems': 1,
        'items': {
          'type': 'array',
          'items': {'type': 'number'},
          'minItems': 2,
          'maxItems': 2,
        },
        'description': '${_description(input)} as [[x, y], ...]',
      },
    },
  ),
  InputKind.distance ||
  InputKind.number ||
  InputKind.angle => _tag(
    'number',
    required: ['value'],
    fields: {
      'value': {
        'type': 'number',
        if (input.kind == InputKind.angle) 'description': 'Degrees',
      },
    },
  ),
  InputKind.integer => _tag(
    'number',
    required: ['value'],
    fields: {
      'value': {'type': 'number'},
    },
  ),
  InputKind.text => _tag(
    'text',
    required: ['value'],
    fields: {
      'value': {'type': 'string'},
    },
  ),
  InputKind.keyword => _tag(
    'text',
    required: ['value'],
    fields: {
      'value': {
        'type': 'string',
        if (input.options.isNotEmpty) 'enum': input.options,
      },
    },
  ),
  InputKind.confirm => _tag(
    'boolean',
    required: ['value'],
    fields: {
      'value': {'type': 'boolean'},
    },
  ),
  InputKind.selection => _tag(
    'selection',
    required: ['ids'],
    fields: {
      'ids': {
        'type': 'array',
        'items': {'type': 'integer'},
        'description': '${_description(input)} (entity ids)',
      },
    },
  ),
  InputKind.entity => _tag(
    'entity',
    required: ['id'],
    fields: {
      'id': {'type': 'integer'},
    },
  ),
  InputKind.window => _tag(
    'points',
    required: ['points'],
    fields: {
      'points': {
        'type': 'array',
        'minItems': 2,
        'items': {
          'type': 'array',
          'items': {'type': 'number'},
          'minItems': 2,
          'maxItems': 2,
        },
        'description': '${_description(input)} as [[x, y], [x, y]]',
      },
    },
  ),
  InputKind.json => _tag(
    'json',
    required: ['value'],
    fields: {'value': <String, Object?>{}},
  ),
};

String _description(InputDecl input) =>
    input.description.isEmpty ? input.name : input.description;

Map<String, Object?> _tag(
  String kind, {
  required Map<String, Object?> fields,
  List<String> required = const [],
}) => {
  'type': 'object',
  'additionalProperties': false,
  'required': ['kind', ...required],
  'properties': {
    'kind': {'const': kind},
    ...fields,
  },
};
