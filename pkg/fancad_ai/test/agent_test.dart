import 'dart:convert';

import 'package:fancad_ai/fancad_ai.dart';
import 'package:fancad_command/fancad_command.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:fancad_ops/fancad_ops.dart';
import 'package:test/test.dart';

LlmToolCall _run(
  String id,
  String path, [
  Map<String, Object?> args = const {},
]) => LlmToolCall(
  id: id,
  name: fancadToolName,
  arguments: {'action': 'run', 'path': path, if (args.isNotEmpty) 'args': args},
);

CommandParams _decodeRun(
  CommandDefinition definition,
  Map<String, Object?> args,
  ChangeSource source,
) {
  var run = CommandParams(source: source);
  for (final input in definition.inputs) {
    if (!args.containsKey(input.name)) continue;
    final base = input.from == null ? null : run.value<Vec2>(input.from!);
    final value = decodeInputValue(args[input.name], input, base: base);
    if (value == null) continue;
    run = run.copyWith(values: {...run.values, input.name: value});
  }
  return run;
}

Future<CommandResult> _runCommand(
  CommandRegistry registry,
  DocumentSession session,
  String id,
  Map<String, Object?> args,
  ChangeSource source,
) {
  final definition = registry.find(id);
  if (definition == null) {
    return Future.value(CommandResult.failed('Unknown command $id'));
  }
  return definition.execute(session, _decodeRun(definition, args, source));
}

void main() {
  late CommandRegistry registry;
  late DocumentSession session;
  late List<String> ran;

  setUp(() {
    registry = CommandRegistry();
    session = DocumentSession(id: 't', document: CadDocument());
    ran = [];
    registry.register(
      HandlerCommand(
        spec: CommandSpec(
          id: 'query.summary',
          title: 'Summary',
          description: 'Summarises the drawing.',
          inputs: const [],
        ),
        risk: CommandRisk.readOnly,
        handler: (session, run) async {
          ran.add('query.summary');
          return CommandResult.ok(
            data: {'entityCount': session.document.entityCount},
          );
        },
      ),
    );
    registry.register(
      HandlerCommand(
        spec: CommandSpec(
          id: 'draw.line',
          title: 'Line',
          description: 'Draws a line.',
          inputs: const [
            InputDecl(kind: InputKind.point, name: 'start'),
            InputDecl(kind: InputKind.point, name: 'end'),
          ],
        ),
        handler: (session, run) async {
          ran.add('draw.line');
          session.edit('LINE', (transaction) {
            transaction.add(
              LineEntity(
                id: 0,
                start: run.value<Vec2>('start') ?? const Vec2.zero(),
                end: run.value<Vec2>('end') ?? const Vec2(1, 0),
              ),
            );
          }, source: run.source);
          return const CommandResult.ok(message: 'drew a line');
        },
      ),
    );
    registry.register(
      HandlerCommand(
        spec: CommandSpec(id: 'edit.erase', title: 'Erase', inputs: const []),
        risk: CommandRisk.destructive,
        handler: (_, _) async {
          ran.add('edit.erase');
          return const CommandResult.ok();
        },
      ),
    );
  });

  Future<CommandResult> execute(
    String id,
    Map<String, Object?> args, {
    String? tab,
  }) {
    return _runCommand(registry, session, id, args, ChangeSource.ai);
  }

  test('a text-only reply does not touch the drawing', () async {
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        const LlmCompletion(text: 'The drawing is empty.'),
      ]),
      registry: registry,
      execute: execute,
    );

    final turn = await agent.run('What is in this drawing?');
    expect(turn.reply, contains('empty'));
    expect(turn.toolCalls, isEmpty);
    expect(session.document.entities, isEmpty);
  });

  test('a text-only reply advertises the fancad and script tools', () async {
    late LlmRequest seen;
    final agent = AgentLoop(
      provider: _CaptureProvider((request) {
        seen = request;
        return const LlmCompletion(text: 'ok');
      }),
      registry: registry,
      execute: execute,
    );
    await agent.run('Hi');
    expect(seen.tools.map((tool) => tool.name), [
      fancadToolName,
      extensionsToolName,
    ]);
    expect(seen.tools.first.description, fancadLlmTool.description);
    expect(seen.tools[1].description, extensionsLlmTool.description);
  });

  test('an empty message does not call the model', () async {
    final provider = ScriptedLlmProvider([
      const LlmCompletion(text: 'should not run'),
    ]);
    final conversation = Conversation();
    final agent = AgentLoop(
      provider: provider,
      registry: registry,
      execute: execute,
      conversation: conversation,
    );

    final turn = await agent.run('   ');
    expect(turn.isOk, isFalse);
    expect(turn.error, contains('empty'));
    expect(provider.remaining, 1);
    expect(conversation.visible, isEmpty);
    expect(conversation.llmMessages, isEmpty);
  });

  test('a read-only tool runs without asking', () async {
    final conversation = Conversation();
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        LlmCompletion(toolCalls: [_run('1', 'query.summary')]),
        const LlmCompletion(text: 'Nothing is drawn yet.'),
      ]),
      registry: registry,
      conversation: conversation,
      execute: execute,
    );

    final turn = await agent.run('Summarise this.');
    expect(ran, ['query.summary']);
    expect(turn.reply, contains('Nothing'));
    expect(turn.cancelled, isFalse);
    final row = conversation.visible.firstWhere(
      (item) => item.role == ChatRole.tool,
    );
    expect(row.text, contains('"path":"query.summary"'));
    final model = conversation.llmMessages.lastWhere(
      (item) => item.role == LlmRole.tool,
    );
    expect(model.content, isNot(contains('"input"')));
  });

  test('a drawing png follows every tool result in that turn', () async {
    registry.register(
      HandlerCommand(
        spec: CommandSpec(
          id: 'print.export',
          title: 'Export',
          inputs: const [],
        ),
        risk: CommandRisk.readOnly,
        handler: (_, _) async => CommandResult.ok(
          data: {
            'bytes': 4,
            'image': {
              'mime': 'image/png',
              'data': base64Encode(const [1, 2, 3, 4]),
            },
          },
        ),
      ),
    );
    late List<LlmMessage> followUp;
    var round = 0;
    final conversation = Conversation();
    final agent = AgentLoop(
      provider: _CaptureProvider((request) {
        round++;
        if (round == 1) {
          return LlmCompletion(
            toolCalls: [
              _run('export', 'print.export', {'format': 'png'}),
              _run('summary', 'query.summary'),
            ],
          );
        }
        followUp = request.messages;
        return const LlmCompletion(text: 'I see the drawing.');
      }),
      registry: registry,
      execute: execute,
      conversation: conversation,
      onToolImage: (convo, images, forModel) async {
        convo.attachToolImages([
          for (final image in images)
            (
              visibleIndex: image.visibleIndex,
              image: LlmImage(id: 'plot-${image.visibleIndex}'),
            ),
        ], forModel: forModel);
      },
    );

    final turn = await agent.run('Look at this.');
    expect(turn.reply, 'I see the drawing.');
    final assistant = followUp.indexWhere(
      (message) => message.toolCalls.isNotEmpty,
    );
    expect(assistant, greaterThanOrEqualTo(0));
    final ids = followUp[assistant].toolCalls.map((call) => call.id).toSet();
    final answered = <String>{};
    var cursor = assistant + 1;
    while (cursor < followUp.length && followUp[cursor].role == LlmRole.tool) {
      answered.add(followUp[cursor].toolCallId ?? '');
      cursor++;
    }
    expect(answered, ids);
    expect(followUp[cursor].role, LlmRole.user);
    expect(followUp[cursor].images, isNotEmpty);
    expect(followUp.skip(cursor + 1), isEmpty);
    final tools = conversation.visible
        .where((message) => message.role == ChatRole.tool)
        .toList();
    expect(tools.first.toolName, 'print.export');
    expect(tools.first.images, isNotEmpty);
    expect(tools.last.images, isEmpty);
  });

  test(
    'a leftover draw runs without asking; a declined delete does not',
    () async {
      var asked = 0;
      final draw = AgentLoop(
        provider: ScriptedLlmProvider([
          LlmCompletion(
            toolCalls: [
              _run('1', 'draw.line', {
                'start': [0, 0],
                'end': [10, 0],
              }),
            ],
          ),
          const LlmCompletion(text: 'Drew a line.'),
        ]),
        registry: registry,
        execute: execute,
        askApproval: (_) async {
          asked++;
          return false;
        },
      );

      final drawn = await draw.run('Draw a line');
      expect(asked, 0);
      expect(drawn.cancelled, isFalse);
      expect(ran, ['draw.line']);
      expect(session.document.entities, hasLength(1));

      final erase = AgentLoop(
        provider: ScriptedLlmProvider([
          LlmCompletion(
            toolCalls: [
              _run('2', 'edit.erase', {
                'ids': [1],
              }),
            ],
          ),
        ]),
        registry: registry,
        execute: execute,
        conversation: Conversation(),
        askApproval: (pending) async {
          asked++;
          expect(pending.calls, hasLength(1));
          expect(pending.calls.single.arguments['path'], 'edit.erase');
          return false;
        },
      );

      final turned = await erase.run('Erase it');
      expect(asked, 1);
      expect(turned.cancelled, isTrue);
      expect(ran, ['draw.line']);
    },
  );

  test('an approved edit applies and one turn is one undo entry', () async {
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [
            _run('1', 'draw.line', {
              'start': [0, 0],
              'end': [10, 0],
            }),
            _run('2', 'draw.line', {
              'start': [0, 1],
              'end': [10, 1],
            }),
          ],
        ),
        const LlmCompletion(text: 'Drew two lines.'),
      ]),
      registry: registry,
      execute: execute,
      history: session.history,
      policy: const ApprovalPolicy(autoApproveEdits: true),
    );

    final turn = await agent.run('Draw two lines');
    expect(turn.isOk, isTrue);
    expect(session.document.entities, hasLength(2));
    expect(session.history.depth, 1);
    expect(session.history.undoEntries.single.label, 'Assistant turn');

    session.undo();
    expect(session.document.entities, isEmpty);
  });

  test('a missing provider reply is reported rather than thrown', () async {
    final agent = AgentLoop(
      provider: ScriptedLlmProvider(const []),
      registry: registry,
      execute: execute,
    );
    final turn = await agent.run('Hello');
    expect(turn.error, isNotNull);
  });

  test('declining a delete still runs the read-only remainder', () async {
    final deltas = <String>[];
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [
            _run('1', 'query.summary'),
            _run('2', 'edit.erase', {
              'ids': [1],
            }),
          ],
        ),
        const LlmCompletion(text: 'Counted, did not erase.'),
      ]),
      registry: registry,
      execute: execute,
      onDelta: deltas.add,
      askApproval: (_) async => false,
    );

    final turn = await agent.run('Summarise then erase');
    expect(ran, ['query.summary']);
    expect(turn.cancelled, isFalse);
    expect(turn.reply, contains('Counted'));
    expect(deltas, ['Counted, did not erase.']);
  });

  test(
    'unknown and thrown tools become failed rows; an unlisted command still runs',
    () async {
      registry.register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'view.zoomIn',
            title: 'Zoom In',
            inputs: const [],
          ),
          handler: (_, _) async {
            ran.add('view.zoomIn');
            return const CommandResult.ok();
          },
        ),
      );
      final conversation = Conversation();
      final agent = AgentLoop(
        provider: ScriptedLlmProvider([
          LlmCompletion(
            toolCalls: [
              const LlmToolCall(id: '1', name: 'no_such_tool', arguments: {}),
              _run('2', 'view.zoomIn'),
              _run('3', 'query.summary'),
            ],
          ),
          const LlmCompletion(text: 'Done.'),
        ]),
        registry: registry,
        conversation: conversation,
        execute: (id, args, {tab}) async {
          if (id == 'query.summary') throw StateError('offline');
          return execute(id, args);
        },
        policy: const ApprovalPolicy(autoApproveEdits: true),
        askApproval: (_) async => true,
      );

      final turn = await agent.run('Zoom and summarise');
      expect(turn.isOk, isTrue);
      expect(ran, ['view.zoomIn']);
      final rows = conversation.visible
          .where((item) => item.role == ChatRole.tool)
          .toList();
      expect(rows, hasLength(3));
      expect(rows[0].text, contains('Unknown tool'));
      expect(rows[1].toolName, 'view.zoomIn');
      expect(rows[2].text, contains('offline'));
    },
  );

  test('streamed leftovers paint tokens as they arrive', () async {
    final conversation = Conversation();
    final deltas = <String>[];
    final agent = AgentLoop(
      provider: _ChunkedProvider(),
      registry: CommandRegistry(),
      execute: (id, args, {tab}) async => CommandResult.failed(id),
      conversation: conversation,
      onDelta: deltas.add,
    );

    final turn = await agent.run('Hi');
    expect(turn.isOk, isTrue);
    expect(deltas, ['Hel', 'lo']);
    expect(
      conversation.visible.where((item) => item.role == ChatRole.assistant),
      hasLength(1),
    );
    expect(
      conversation.visible
          .singleWhere((item) => item.role == ChatRole.assistant)
          .text,
      'Hello',
    );
  });

  test('a leftover incomplete tool call retries without streaming', () async {
    final lineRegistry = CommandRegistry()
      ..register(
        HandlerCommand(
          spec: CommandSpec(
            id: 'draw.line',
            title: 'Line',
            inputs: const [
              InputDecl(kind: InputKind.point, name: 'start'),
              InputDecl(kind: InputKind.point, name: 'end'),
            ],
          ),
          handler: (session, run) async {
            session.edit('LINE', (transaction) {
              transaction.add(
                LineEntity(
                  id: 0,
                  start: run.value<Vec2>('start') ?? const Vec2.zero(),
                  end: run.value<Vec2>('end') ?? const Vec2(1, 0),
                ),
              );
            }, source: run.source);
            return const CommandResult.ok();
          },
        ),
      );
    final lineSession = DocumentSession(id: 't', document: CadDocument());
    final provider = _IncompleteToolProvider();
    final agent = AgentLoop(
      provider: provider,
      registry: lineRegistry,
      execute: (id, args, {tab}) =>
          _runCommand(lineRegistry, lineSession, id, args, ChangeSource.ai),
      policy: const ApprovalPolicy(autoApproveEdits: true),
    );

    final turn = await agent.run('Draw a line');
    expect(turn.isOk, isTrue);
    // Incomplete args stream once, the retry is one-shot, then the leftover
    // follow-up after the tool ran streams the closing sentence.
    expect(provider.streamed, 2);
    expect(provider.oneShot, 1);
    expect(lineSession.document.entityCount, 1);
  });

  test(
    'leftover reasoning tokens paint a thinking card, not the reply',
    () async {
      final conversation = Conversation();
      final agent = AgentLoop(
        provider: _ReasoningProvider(),
        registry: CommandRegistry(),
        execute: (id, args, {tab}) async => CommandResult.failed(id),
        conversation: conversation,
      );

      final turn = await agent.run('Hi');
      expect(turn.isOk, isTrue);
      expect(turn.reply, 'Hello');
      expect(conversation.visible.map((item) => item.role), [
        ChatRole.user,
        ChatRole.reasoning,
        ChatRole.assistant,
      ]);
      expect(conversation.visible[1].text, 'think first');
      expect(conversation.llmMessages.last.content, 'Hello');
      expect(conversation.llmMessages.last.content, isNot(contains('think')));
    },
  );

  test('ask pauses the turn until the user picks an option', () async {
    late SessionQuestion seen;
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [
            LlmToolCall(
              id: '1',
              name: askToolId,
              arguments: {
                'question': 'Fillet or chamfer?',
                'options': [
                  {'id': 'fillet', 'label': 'Fillet 10'},
                  {'id': 'chamfer', 'label': 'Chamfer'},
                ],
              },
            ),
          ],
        ),
        const LlmCompletion(text: 'Fillet 10 it is.'),
      ]),
      registry: registry,
      execute: execute,
      askQuestion: (question) async {
        seen = question;
        return {'status': 'ok', 'id': 'fillet', 'label': 'Fillet 10'};
      },
    );

    final turn = await agent.run('Clean up the corner');
    expect(seen.question, contains('Fillet'));
    expect(turn.reply, contains('Fillet 10'));
  });

  test('fancad run path=session.ask is unknown', () async {
    final conversation = Conversation();
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [
            _run('1', 'session.ask', {
              'question': 'Fillet or chamfer?',
              'options': [
                {'id': 'fillet', 'label': 'Fillet 10'},
                {'id': 'chamfer', 'label': 'Chamfer'},
              ],
            }),
          ],
        ),
        const LlmCompletion(text: 'Use ask instead.'),
      ]),
      registry: registry,
      conversation: conversation,
      execute: execute,
      askQuestion: (question) async {
        fail('should not ask via fancad: $question');
      },
    );

    await agent.run('Clean up the corner');
    final row = conversation.visible.firstWhere(
      (item) => item.role == ChatRole.tool,
    );
    expect(row.text, contains('Unknown path: session.ask'));
  });

  test('ask is advertised when an asker is set', () async {
    late LlmRequest seen;
    final agent = AgentLoop(
      provider: _CaptureProvider((request) {
        seen = request;
        return const LlmCompletion(text: 'Hello');
      }),
      registry: registry,
      execute: execute,
      askQuestion: (question) async {
        fail('should not ask: $question');
      },
    );

    await agent.run('Hello');
    expect(seen.tools.map((tool) => tool.name), [
      fancadToolName,
      extensionsToolName,
      askToolId,
    ]);
    expect(seen.tools.last.description, askLlmTool.description);
    expect(seen.messages.first.content, isNot(contains('Available tools:')));
  });

  test('exec runs above the command registry and returns the value', () async {
    final conversation = Conversation();
    final sources = <String>[];
    var asked = false;
    final agent = AgentLoop(
      provider: ScriptedLlmProvider([
        const LlmCompletion(
          toolCalls: [
            LlmToolCall(
              id: '1',
              name: execToolId,
              arguments: {'source': '1 + 1'},
            ),
          ],
        ),
        const LlmCompletion(text: 'Two.'),
      ]),
      registry: registry,
      conversation: conversation,
      execute: (id, args, {tab}) async {
        sources.add('command:$id');
        return execute(id, args, tab: tab);
      },
      execCode: (source) async {
        sources.add(source);
        return {'status': 'ok', 'value': 2};
      },
      askApproval: (_) async {
        asked = true;
        return true;
      },
    );

    final turn = await agent.run('What is one plus one?');
    expect(turn.isOk, isTrue);
    expect(asked, isTrue);
    expect(sources, ['1 + 1']);
    expect(registry.find(execToolId), isNull);
    expect(turn.reply, 'Two.');
    final row = conversation.visible.firstWhere(
      (item) => item.role == ChatRole.tool,
    );
    expect(row.toolName, execToolId);
    expect(row.text, contains('"value":2'));
    expect(row.text, contains('"message":"2"'));
    expect(row.text, contains('"source":"1 + 1"'));
    final model = conversation.llmMessages.lastWhere(
      (item) => item.role == LlmRole.tool,
    );
    expect(model.content, isNot(contains('source')));
    expect(agent.advertisedTools.map((tool) => tool.name), [
      fancadToolName,
      extensionsToolName,
      execToolId,
    ]);
  });

  test(
    'drawing and session stay out of the prompt so the model queries them',
    () async {
      late LlmRequest seen;
      final agent = AgentLoop(
        provider: _CaptureProvider((request) {
          seen = request;
          return const LlmCompletion(text: 'Done.');
        }),
        registry: registry,
        execute: execute,
      );
      await agent.run('Summarise');
      final prompt = seen.messages.first.content;
      expect(prompt, contains('query.summary'));
      expect(prompt, contains('query.session'));
      expect(prompt, isNot(contains('Active drawing:')));
      expect(prompt, isNot(contains('Session:')));
      expect(prompt, isNot(contains('selection: 1 object')));
    },
  );

  test('a full context stubs old tool JSON before the next request', () async {
    final conversation = Conversation();
    conversation.addUser('offset the left turtle');
    conversation.addAssistantLlm(
      const LlmMessage.assistant(
        '',
        toolCalls: [LlmToolCall(id: '1', name: 'fancad', arguments: {})],
      ),
    );
    conversation.addToolResult(
      call: const LlmToolCall(id: '1', name: 'fancad', arguments: {}),
      content: 'entity-dump:${'x' * 2000}',
    );
    late LlmRequest seen;
    final agent = AgentLoop(
      provider: _CaptureProvider((request) {
        seen = request;
        return const LlmCompletion(text: 'Moved them.');
      }),
      registry: registry,
      execute: execute,
      conversation: conversation,
      contextWindowTokens: 200,
    );

    await agent.run('now the right one');
    final tool = seen.messages.firstWhere((item) => item.role == LlmRole.tool);
    expect(tool.content, startsWith('omitted:'));
    expect(tool.content, isNot(contains('entity-dump:')));
    expect(seen.messages.last.content, 'now the right one');
    expect(conversation.visible[1].text, contains('entity-dump:'));
  });

  test('a context-overflow error compact-retries the round once', () async {
    final conversation = Conversation();
    conversation.addUser('offset the left turtle');
    conversation.addAssistantLlm(
      const LlmMessage.assistant(
        '',
        toolCalls: [LlmToolCall(id: '1', name: 'fancad', arguments: {})],
      ),
    );
    conversation.addToolResult(
      call: const LlmToolCall(id: '1', name: 'fancad', arguments: {}),
      content: '{"entities":[${List.generate(20, (i) => i).join(',')}]}',
    );
    var calls = 0;
    final agent = AgentLoop(
      provider: _OverflowThenOkProvider(() => calls++),
      registry: registry,
      execute: execute,
      conversation: conversation,
    );

    final turn = await agent.run('now the right one');
    expect(turn.isOk, isTrue);
    expect(turn.reply, 'Moved.');
    expect(calls, 2);
    expect(isToolStubContent(conversation.llmMessages[2].content), isTrue);
  });

  test('prompt tokens under the window do not ask to compact', () async {
    final conversation = _dumpConversation();
    var asked = 0;
    final provider = ScriptedLlmProvider([
      LlmCompletion(
        toolCalls: [_run('2', 'query.summary')],
        usage: const LlmUsage(promptTokens: LlmUsage.contextWindowTokens),
      ),
      const LlmCompletion(text: 'Moved them.'),
    ]);
    final agent = AgentLoop(
      provider: provider,
      registry: registry,
      execute: execute,
      conversation: conversation,
      askCompact: () async {
        asked++;
        return true;
      },
    );

    final turn = await agent.run('now the right one');
    expect(turn.isOk, isTrue);
    expect(asked, 0);
    final followUp = provider.requests[1].messages.firstWhere(
      (item) => item.role == LlmRole.tool,
    );
    expect(followUp.content, contains('entity-dump:'));
  });

  test(
    'prompt tokens over the window ask once, and a later reading under it does not',
    () async {
      final conversation = _dumpConversation();
      var asked = 0;
      final window = LlmUsage.contextWindowTokens;
      final provider = ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [_run('2', 'query.summary')],
          usage: LlmUsage(promptTokens: window + 1),
        ),
        LlmCompletion(
          toolCalls: [_run('3', 'query.summary')],
          usage: LlmUsage(promptTokens: window),
        ),
        const LlmCompletion(text: 'Done.'),
      ]);
      final agent = AgentLoop(
        provider: provider,
        registry: registry,
        execute: execute,
        conversation: conversation,
        askCompact: () async {
          asked++;
          return true;
        },
      );

      final turn = await agent.run('now the right one');
      expect(turn.isOk, isTrue);
      expect(asked, 1);
      expect(provider.requests, hasLength(3));
      final before = provider.requests[0].messages.firstWhere(
        (item) => item.role == LlmRole.tool,
      );
      expect(before.content, contains('entity-dump:'));
      final after = provider.requests[1].messages.firstWhere(
        (item) => item.role == LlmRole.tool,
      );
      expect(after.content, startsWith('omitted:'));
      expect(conversation.visible[1].text, contains('entity-dump:'));
      final later = provider.requests[2].messages.where(
        (item) =>
            item.role == LlmRole.tool && item.content.contains('entityCount'),
      );
      expect(later, isNotEmpty);
    },
  );

  test(
    'an agreed prompt size is not asked again until a larger reading',
    () async {
      var asked = 0;
      final window = LlmUsage.contextWindowTokens;
      final provider = ScriptedLlmProvider([
        LlmCompletion(
          toolCalls: [_run('2', 'query.summary')],
          usage: LlmUsage(promptTokens: window + 1),
        ),
        LlmCompletion(
          toolCalls: [_run('3', 'query.summary')],
          usage: LlmUsage(promptTokens: window + 1),
        ),
        LlmCompletion(
          toolCalls: [_run('4', 'query.summary')],
          usage: LlmUsage(promptTokens: window + 2),
        ),
        const LlmCompletion(text: 'Done.'),
      ]);
      final agent = AgentLoop(
        provider: provider,
        registry: registry,
        execute: execute,
        conversation: _dumpConversation(),
        askCompact: () async {
          asked++;
          return true;
        },
      );

      final turn = await agent.run('now the right one');
      expect(turn.isOk, isTrue);
      expect(asked, 2);
      expect(provider.requests, hasLength(4));
    },
  );

  test('declining a full context stops the turn without an error', () async {
    var asked = 0;
    final provider = ScriptedLlmProvider([
      LlmCompletion(
        toolCalls: [_run('2', 'query.summary')],
        usage: const LlmUsage(promptTokens: LlmUsage.contextWindowTokens + 1),
      ),
      const LlmCompletion(text: 'Moved them.'),
    ]);
    final agent = AgentLoop(
      provider: provider,
      registry: registry,
      execute: execute,
      conversation: _dumpConversation(),
      askCompact: () async {
        asked++;
        return false;
      },
    );

    final stopped = await agent.run('now the right one');
    expect(stopped.cancelled, isTrue);
    expect(stopped.error, isNull);
    expect(asked, 1);
    expect(provider.requests, hasLength(1));
  });

  test('a context-length rejection asks, then compact-retries once', () async {
    final conversation = _dumpConversation();
    var asked = 0;
    var calls = 0;
    final agent = AgentLoop(
      provider: _OverflowThenOkProvider(() => calls++),
      registry: registry,
      execute: execute,
      conversation: conversation,
      askCompact: () async {
        asked++;
        return true;
      },
    );

    final turn = await agent.run('now the right one');
    expect(turn.isOk, isTrue);
    expect(turn.reply, 'Moved.');
    expect(asked, 1);
    expect(calls, 2);
    expect(isToolStubContent(conversation.llmMessages[2].content), isTrue);
    expect(conversation.visible[1].text, contains('entity-dump:'));
  });

  test('declining a context-length rejection stops without an error', () async {
    var calls = 0;
    final agent = AgentLoop(
      provider: _OverflowThenOkProvider(() => calls++),
      registry: registry,
      execute: execute,
      conversation: _dumpConversation(),
      askCompact: () async => false,
    );

    final stopped = await agent.run('now the right one');
    expect(stopped.cancelled, isTrue);
    expect(stopped.error, isNull);
    expect(calls, 1);
  });
}

Conversation _dumpConversation() {
  final conversation = Conversation();
  conversation.addUser('offset the left turtle');
  conversation.addAssistantLlm(
    const LlmMessage.assistant(
      '',
      toolCalls: [LlmToolCall(id: '1', name: 'fancad', arguments: {})],
    ),
  );
  conversation.addToolResult(
    call: const LlmToolCall(id: '1', name: 'fancad', arguments: {}),
    content: 'entity-dump:${'x' * 2000}',
  );
  return conversation;
}

class _OverflowThenOkProvider extends LlmProvider {
  _OverflowThenOkProvider(this.onCall);

  final int Function() onCall;

  @override
  String get name => 'overflow';

  @override
  Stream<LlmEvent> complete(LlmRequest request) async* {
    final n = onCall();
    if (n == 0) {
      yield const LlmError('This model maximum context length exceeded');
      return;
    }
    yield const LlmTextDelta('Moved.');
    yield const LlmFinished();
  }
}

class _CaptureProvider extends LlmProvider {
  _CaptureProvider(this.onRequest);

  final LlmCompletion Function(LlmRequest request) onRequest;

  @override
  String get name => 'capture';

  @override
  Stream<LlmEvent> complete(LlmRequest request) async* {
    final completion = onRequest(request);
    if (completion.text.isNotEmpty) yield LlmTextDelta(completion.text);
    if (completion.toolCalls.isNotEmpty) {
      yield LlmToolCalls(completion.toolCalls);
    }
    yield LlmFinished(finishReason: completion.finishReason);
  }
}

class _ChunkedProvider extends LlmProvider {
  @override
  String get name => 'chunked';

  @override
  Stream<LlmEvent> complete(LlmRequest request) async* {
    yield const LlmTextDelta('Hel');
    yield const LlmTextDelta('lo');
    yield const LlmFinished();
  }
}

class _ReasoningProvider extends LlmProvider {
  @override
  String get name => 'reasoning';

  @override
  Stream<LlmEvent> complete(LlmRequest request) async* {
    yield const LlmReasoningDelta('think first');
    yield const LlmTextDelta('Hello');
    yield const LlmFinished();
  }
}

class _IncompleteToolProvider extends LlmProvider {
  @override
  String get name => 'incomplete';

  var streamed = 0;
  var oneShot = 0;

  @override
  Stream<LlmEvent> complete(LlmRequest request) async* {
    if (request.stream) {
      streamed++;
      if (oneShot > 0) {
        yield const LlmTextDelta('Drew it.');
        yield const LlmFinished();
        return;
      }
      yield const LlmToolCalls([
        LlmToolCall(
          id: '1',
          name: fancadToolName,
          arguments: {'action': 'run', 'path': 'draw.line'},
        ),
      ]);
      yield const LlmFinished(finishReason: 'tool_calls');
      return;
    }
    oneShot++;
    yield const LlmToolCalls([
      LlmToolCall(
        id: '1',
        name: fancadToolName,
        arguments: {
          'action': 'run',
          'path': 'draw.line',
          'args': {
            'start': [0, 0],
            'end': [4, 0],
          },
        },
      ),
    ]);
    yield const LlmFinished();
  }
}
