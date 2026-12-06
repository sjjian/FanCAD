import 'package:fancad_ai/fancad_ai.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_ops/fancad_ops.dart';
import 'package:test/test.dart';

HandlerCommand _command({
  required String id,
  required String title,
  CommandRisk risk = CommandRisk.edit,
}) => HandlerCommand(
  spec: CommandSpec(id: id, title: title, inputs: const []),
  risk: risk,
  handler: (_, _) async => const CommandResult.ok(),
);

void main() {
  late CommandRegistry registry;

  setUp(() {
    registry = CommandRegistry()
      ..register(
        _command(
          id: 'query.summary',
          title: 'Summary',
          risk: CommandRisk.readOnly,
        ),
      )
      ..register(_command(id: 'draw.line', title: 'Line'))
      ..register(
        _command(
          id: 'edit.erase',
          title: 'Erase',
          risk: CommandRisk.destructive,
        ),
      )
      ..register(_command(id: 'file.save', title: 'Save'));
  });

  test('only deletes ask; leftover draw and save calls run', () {
    const policy = ApprovalPolicy();
    expect(policy.requiresApproval(registry.find('query.summary')!), isFalse);
    expect(policy.requiresApproval(registry.find('draw.line')!), isFalse);
    expect(policy.requiresApproval(registry.find('edit.erase')!), isTrue);
    expect(policy.requiresApproval(registry.find('file.save')!), isFalse);

    const auto = ApprovalPolicy(autoApproveEdits: true);
    expect(auto.requiresApproval(registry.find('draw.line')!), isFalse);
    expect(auto.requiresApproval(registry.find('edit.erase')!), isFalse);
  });

  test('arguments can make a call destructive', () {
    const policy = ApprovalPolicy();
    final apply = HandlerCommand(
      spec: CommandSpec(id: 'edit.apply', title: 'Apply', inputs: const []),
      riskOf: (args) =>
          args['replace'] == true ? CommandRisk.destructive : CommandRisk.edit,
      handler: (_, _) async => const CommandResult.ok(),
    );
    expect(policy.requiresApproval(apply), isFalse);
    expect(policy.requiresApproval(apply, const {'replace': false}), isFalse);
    expect(policy.requiresApproval(apply, const {'replace': true}), isTrue);
  });

  test('pendingOf keeps only the calls that need a decision', () {
    const policy = ApprovalPolicy();
    expect(
      policy.pendingOf(const [
        LlmToolCall(
          id: '1',
          name: fancadToolName,
          arguments: {'action': 'run', 'path': 'query.summary'},
        ),
        LlmToolCall(
          id: '2',
          name: fancadToolName,
          arguments: {'action': 'run', 'path': 'draw.line'},
        ),
      ], registry),
      isNull,
    );

    final pending = policy.pendingOf(const [
      LlmToolCall(
        id: '1',
        name: fancadToolName,
        arguments: {'action': 'run', 'path': 'query.summary'},
      ),
      LlmToolCall(
        id: '2',
        name: fancadToolName,
        arguments: {
          'action': 'run',
          'path': 'edit.erase',
          'args': {
            'ids': [4, 7],
          },
        },
      ),
      LlmToolCall(id: '3', name: 'unknown_tool', arguments: {}),
    ], registry)!;
    expect(pending.calls, hasLength(1));
    expect(pending.title, 'Allow Erase?');
    expect(pending.details, contains('Erase'));
    expect(pending.details, isNot(contains('ids=')));
    expect(pending.highlightIds, [4, 7]);
    expect(pending.isNotEmpty, isTrue);
  });

  test('several pending calls share one title and list each command', () {
    const pending = PendingChangeSet(
      calls: [
        LlmToolCall(id: '1', name: 'edit_erase', arguments: {}),
        LlmToolCall(id: '2', name: 'file_save', arguments: {'path': '/a.dxf'}),
      ],
      commands: [
        HandlerCommand(
          spec: CommandSpec(id: 'edit.erase', title: 'Erase', inputs: []),
          handler: _noop,
        ),
        HandlerCommand(
          spec: CommandSpec(id: 'file.save', title: 'Save', inputs: []),
          handler: _noop,
        ),
      ],
      highlightIds: [1],
    );
    expect(pending.title, 'Allow 2 changes?');
    expect(pending.details, contains('Erase'));
    expect(pending.details, contains('Save'));
    expect(pending.details, isNot(contains('path=')));
    expect(pending.details, contains('Affects 1 object(s).'));
  });

  test('leftover tool arguments do not appear in approval details', () {
    const pending = PendingChangeSet(
      calls: [
        LlmToolCall(
          id: '1',
          name: 'draw_ellipse',
          arguments: {
            'center': [0, 55],
            'axisEnd': [0, 66],
            'otherRadius': 13,
            'mystery': 'leftover',
          },
        ),
        LlmToolCall(
          id: '2',
          name: 'draw_ellipse',
          arguments: {
            'center': [10, 0],
          },
        ),
      ],
      commands: [
        HandlerCommand(
          spec: CommandSpec(id: 'draw.ellipse', title: 'Ellipse', inputs: []),
          handler: _noop,
        ),
        HandlerCommand(
          spec: CommandSpec(id: 'draw.ellipse', title: 'Ellipse', inputs: []),
          handler: _noop,
        ),
      ],
    );

    expect(pending.groupedTitles, ['Ellipse ×2']);
    expect(pending.details, 'Ellipse ×2');
    expect(pending.details, isNot(contains('center')));
    expect(pending.details, isNot(contains('mystery')));
    expect(pending.details, isNot(contains('otherRadius')));
  });

  test('a leftover draw batch does not wait for approval', () {
    final ellipseRegistry = CommandRegistry()
      ..register(
        HandlerCommand(
          spec: CommandSpec(id: 'draw.ellipse', title: 'Ellipse', inputs: []),
          handler: _noop,
        ),
      )
      ..register(
        HandlerCommand(
          spec: CommandSpec(id: 'edit.erase', title: 'Erase', inputs: const []),
          risk: CommandRisk.destructive,
          handler: _noop,
        ),
      );

    const policy = ApprovalPolicy();
    expect(
      policy.pendingOf(const [
        LlmToolCall(
          id: '1',
          name: 'draw_ellipse',
          arguments: {
            'center': [0, 0],
            'leftover': true,
          },
        ),
      ], ellipseRegistry),
      isNull,
    );

    final pending = policy.pendingOf(const [
      LlmToolCall(
        id: '1',
        name: fancadToolName,
        arguments: {'action': 'run', 'path': 'draw.ellipse'},
      ),
      LlmToolCall(
        id: '2',
        name: fancadToolName,
        arguments: {
          'action': 'run',
          'path': 'edit.erase',
          'args': {
            'ids': [3],
            'mystery': 'leftover',
          },
        },
      ),
    ], ellipseRegistry)!;
    expect(pending.calls, hasLength(1));
    expect(pending.calls.single.arguments['path'], 'edit.erase');
    expect(pending.details, isNot(contains('mystery')));
    expect(pending.details, isNot(contains('center')));
  });
}

Future<CommandResult> _noop(DocumentSession session, CommandParams run) async =>
    const CommandResult.ok();
