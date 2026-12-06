import 'package:fancad/fancad.dart';
import 'package:fancad_ai/fancad_ai.dart';
import 'package:fancad_command_runtime/fancad_command.dart';
import 'package:fancad_command_v2/fancad_command_v2.dart';
import 'package:fancad_core/fancad_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/workspace.dart';

Future<CommandResult> _noop(CommandContext context) async =>
    const CommandResult.ok();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Headless headless({SettingsStore? settings}) {
    final store = settings ?? SettingsStore.inMemory();
    store.set(SettingsKeys.aiApiKeyRef, 'FANCAD_TEST_MISSING_KEY');
    store.set(SettingsKeys.aiApiKey, '');
    return Headless(settings: store, document: false);
  }

  AssistantNotifier controller({SettingsStore? settings}) => headless(
    settings: settings,
  ).container.read(assistantNotifierProvider.notifier);

  test('model, endpoint and auto-approve persist in settings', () {
    final store = SettingsStore.inMemory();
    store.set(SettingsKeys.aiApiKeyRef, 'FANCAD_TEST_MISSING_KEY');
    store.set(SettingsKeys.aiApiKey, '');
    final app = Headless(settings: store, document: false);
    final ai = app.container.read(assistantNotifierProvider.notifier);
    final accounts = app.container.read(
      assistantAccountsNotifierProvider.notifier,
    );
    var ticks = 0;
    var accountTicks = 0;
    app.container.listen(assistantNotifierProvider, (_, _) => ticks++);
    app.container.listen(
      assistantAccountsNotifierProvider,
      (_, _) => accountTicks++,
    );

    ai.setDraft('draw a line');
    accounts.setModel('deepseek-chat');
    accounts.setBaseUrl('http://127.0.0.1:9/v1');
    accounts.setAutoApprove(true);
    accounts.setApiKey('sk-test');

    expect(ai.state.activeChat.draft, 'draw a line');
    expect(accounts.state.activeProfile.model, 'deepseek-chat');
    expect(accounts.state.activeProfile.baseUrl, 'http://127.0.0.1:9/v1');
    expect(accounts.state.autoApprove, isTrue);
    expect(accounts.state.activeProfile.apiKey, 'sk-test');
    expect(accounts.state.activeProfile.model, 'deepseek-chat');
    expect(accounts.state.activeProfile.apiKey, 'sk-test');
    expect(ticks, 1);
    expect(accountTicks, 4);
  });

  test('selecting a leftover profile swaps model, endpoint and key', () {
    final app = headless();
    final ai = app.container.read(assistantNotifierProvider.notifier);
    final accounts = app.container.read(
      assistantAccountsNotifierProvider.notifier,
    );
    accounts.setModel('deepseek-chat');
    accounts.setBaseUrl('https://api.deepseek.com/v1');
    accounts.setApiKey('sk-one');
    accounts.addProfile();
    accounts.setModel('gpt-4o-mini');
    accounts.setBaseUrl('https://api.openai.com/v1');
    accounts.setApiKey('sk-two');

    expect(accounts.state.profiles, hasLength(2));
    expect(accounts.state.activeProfile.model, 'gpt-4o-mini');

    accounts.selectProfile(accounts.state.profiles.first.id);
    expect(accounts.state.activeProfile.model, 'deepseek-chat');
    expect(accounts.state.activeProfile.baseUrl, 'https://api.deepseek.com/v1');
    expect(accounts.state.activeProfile.apiKey, 'sk-one');
    expect(accounts.state.activeProfile.model, 'deepseek-chat');

    ai.debugSetBusy(true);
    accounts.selectProfile(accounts.state.profiles.last.id);
    expect(accounts.state.activeProfile.model, 'deepseek-chat');
  });

  test(
    'vision is copied onto a new profile and a text model cannot continue',
    () async {
      final app = headless();
      final ai = app.container.read(assistantNotifierProvider.notifier);
      final accounts = app.container.read(
        assistantAccountsNotifierProvider.notifier,
      );
      expect(accounts.state.activeProfile.vision, isFalse);
      accounts.setVision(true);
      accounts.addProfile();
      expect(accounts.state.profiles.first.vision, isTrue);
      expect(accounts.state.activeProfile.vision, isTrue);
      expect(AssistantProfileModel.fromJson({'id': 'x'}).vision, isFalse);
      expect(
        AssistantProfileModel.fromJson({'id': 'y', 'vision': true}).vision,
        isTrue,
      );

      accounts.setVision(false);
      ai.state.activeChat.conversation.addUser(
        'look',
        images: const [LlmImage(id: 'shot')],
      );
      await ai.send('what is this');
      expect(ai.state.activeChat.conversation.visible, hasLength(1));
      expect(ai.state.error, isNull);
      expect(
        assistantNeedsVision(
          vision: false,
          conversationHasImages: true,
          pendingImages: false,
        ),
        isTrue,
      );
      expect(
        assistantNeedsVision(
          vision: true,
          conversationHasImages: true,
          pendingImages: false,
        ),
        isFalse,
      );
    },
  );

  test('a new session is created even when the current chat is empty', () {
    final ai = controller();
    expect(ai.state.chats, hasLength(1));
    final previous = ai.state.activeChat.id;
    ai.newSession();
    expect(ai.state.chats, hasLength(2));
    expect(ai.state.activeChat.id, isNot(previous));
    expect(ai.state.activeChat.conversation.visible, isEmpty);
    expect(
      ai.state.chats
          .firstWhere((chat) => chat.id == previous)
          .conversation
          .visible,
      isEmpty,
    );
  });

  test('new session keeps leftover messages on the previous thread', () {
    final ai = controller();
    ai.state.activeChat.conversation.addUser('draw a turtle');
    ai.newSession();
    expect(ai.state.activeChat.conversation.visible, isEmpty);
    expect(ai.state.chats, hasLength(2));
    final leftover = ai.state.chats.firstWhere(
      (chat) => chat.conversation.visible.isNotEmpty,
    );
    ai.selectSession(leftover.id);
    expect(
      ai.state.activeChat.conversation.visible.single.text,
      'draw a turtle',
    );
    expect(ai.state.activeChat.id, leftover.id);
  });

  test('a leftover stored chat is the active thread', () {
    final store = SettingsStore.inMemory({
      SettingsKeys.aiApiKeyRef: 'FANCAD_TEST_MISSING_KEY',
      SettingsKeys.aiApiKey: '',
      SettingsKeys.aiActiveChat: 'c1',
      SettingsKeys.aiChats: [
        {
          'id': 'c1',
          'title': 'draw a turtle',
          'visible': [
            {'role': 'user', 'text': 'draw a turtle'},
          ],
          'llm': [
            {'role': 'user', 'content': 'draw a turtle'},
          ],
        },
      ],
    });
    final ai = controller(settings: store);
    expect(ai.state.activeChat.id, 'c1');
    expect(
      ai.state.activeChat.conversation.visible.single.text,
      'draw a turtle',
    );
    expect(
      ai.state.activeChat.conversation.visible.single.text,
      isNot(contains('status')),
    );
  });

  test('clear drops leftover usage so the ring starts empty', () {
    final ai = controller();
    ai.debugSetUsage(const LlmUsage(promptTokens: 12400));
    expect(ai.state.activeChat.usage, isNotNull);
    ai.clear();
    expect(ai.state.activeChat.usage, isNull);
  });

  test(
    'an empty send is ignored and a missing key is an error, not a hang',
    () async {
      final ai = controller();
      await ai.send('   ');
      expect(ai.state.error, isNull);
      expect(ai.state.busy, isFalse);
      expect(ai.state.activeChat.conversation.visible, isEmpty);

      ai.setDraft('draw a circle');
      await ai.send();
      expect(ai.isConfigured, isFalse);
      expect(ai.state.error, contains('Paste one in Settings'));
      expect(ai.state.busy, isFalse);
      expect(ai.state.activeChat.draft, 'draw a circle');
    },
  );

  test('a message sends when no drawing is open', () async {
    final app = headless();
    final ai = app.container.read(assistantNotifierProvider.notifier);
    final accounts = app.container.read(
      assistantAccountsNotifierProvider.notifier,
    );
    accounts.setApiKey('sk-test');
    accounts.setBaseUrl('http://127.0.0.1:9/v1');
    expect(ai.workspace.active, isNull);

    await ai.send('hello');

    expect(ai.state.error, isNot(contains('Open a drawing first')));
    expect(ai.state.busy, isFalse);
    expect(ai.state.activeChat.conversation.visible.first.text, 'hello');
  });

  test('clearing a leftover pasted key forgets it', () {
    final app = headless();
    final ai = app.container.read(assistantNotifierProvider.notifier);
    final accounts = app.container.read(
      assistantAccountsNotifierProvider.notifier,
    );
    accounts.setApiKey('sk-x');
    expect(accounts.state.activeProfile.apiKey, 'sk-x');
    accounts.setApiKey('');
    expect(accounts.state.activeProfile.apiKey, isEmpty);
    expect(ai.isConfigured, isFalse);
  });

  test('clear drops a leftover error so the next turn starts clean', () async {
    final ai = controller();
    await ai.send('hello');
    expect(ai.state.error, isNotNull);

    ai.clear();
    expect(ai.state.error, isNull);
    expect(ai.state.activeChat.conversation.visible, isEmpty);
  });

  test('leftover pending args stay out of the in-panel approval', () async {
    final ai = controller();
    ai.workspace.newDocument();
    const pending = PendingChangeSet(
      calls: [
        LlmToolCall(
          id: '1',
          name: 'draw_ellipse',
          arguments: {
            'center': [0, 55],
            'mystery': 'leftover',
          },
        ),
      ],
      commands: [
        CommandDescriptor(
          spec: CommandSpec(id: 'draw.ellipse', title: 'Ellipse', inputs: []),
          handler: _noop,
        ),
      ],
      highlightIds: [7, 8],
    );

    final future = ai.debugAskApproval(pending);
    expect(ai.state.approval, isNotNull);
    expect(ai.state.approval!.details, isNot(contains('center')));
    expect(ai.state.approval!.details, isNot(contains('mystery')));
    expect(ai.workspace.state.highlightIds, [7, 8]);

    ai.acceptPending();
    expect(await future, isTrue);
    expect(ai.state.approval, isNull);
    expect(ai.workspace.state.highlightIds, isEmpty);
  });

  test(
    'clear rejects leftover pending approval so the turn does not hang',
    () async {
      final ai = controller();
      const pending = PendingChangeSet(
        calls: [LlmToolCall(id: '1', name: 'draw_circle', arguments: {})],
        commands: [
          CommandDescriptor(
            spec: CommandSpec(id: 'draw.circle', title: 'Circle', inputs: []),
            handler: _noop,
          ),
        ],
      );

      final future = ai.debugAskApproval(pending);
      expect(ai.state.approval, isNotNull);
      ai.clear();
      expect(await future, isFalse);
      expect(ai.state.approval, isNull);
    },
  );

  test('an ask card does not highlight every referenced object', () async {
    final ai = controller();
    const question = SessionQuestion(
      question: 'Which turtle?',
      options: [
        SessionAskOption(id: 'left', label: 'Left'),
        SessionAskOption(id: 'right', label: 'Right'),
      ],
      ids: [1, 2, 3, 4],
    );
    final future = ai.debugAskQuestion(question);
    expect(ai.state.question, isNotNull);
    expect(ai.workspace.state.highlightIds, isEmpty);
    ai.cancelQuestion();
    expect(await future, {'status': 'cancelled'});
  });

  test('testProfile without a key notifies an error', () async {
    final app = headless();
    final ai = app.container.read(assistantNotifierProvider.notifier);
    final accounts = app.container.read(
      assistantAccountsNotifierProvider.notifier,
    );
    await accounts.testProfile(accounts.state.activeProfile);
    expect(ai.workspace.state.notices, isNotEmpty);
    expect(ai.workspace.state.notices.last.isError, isTrue);
    expect(ai.workspace.state.notices.last.message, contains('No API key'));
  });

  test('a dragged region is a bbox pin and hover draws that box', () {
    final ai = controller();
    final tab = ai.workspace.newDocument();
    ai.toggleBboxPick();
    expect(ai.state.pickingBbox, isTrue);
    ai.toggleBboxPick();
    expect(ai.state.pickingBbox, isFalse);
    ai.toggleBboxPick();
    ai.pinBbox(40, 50, 10, 20);
    expect(ai.state.pickingBbox, isFalse);
    final pin = ai.state.pins.single;
    expect(pin.kind, ComposerPinKind.bbox);
    expect(pin.tabId, tab.session.id);
    expect(pin.x1, 10);
    expect(pin.y1, 20);
    expect(pin.x2, 40);
    expect(pin.y2, 50);
    expect(
      formatComposerPin(pin),
      '@bbox[tab=${tab.session.id} x1=10 y1=20 x2=40 y2=50]',
    );
    ai.hoverPin(pin);
    expect(ai.state.hoverFrame, [10, 20, 40, 50]);
    expect(ai.state.hoverFrameTab, tab.session.id);
    ai.hoverPin(null);
    expect(ai.state.hoverFrame, isNull);

    final other = ai.workspace.newDocument(title: 'Other');
    final elsewhere = ComposerPinModel.bbox(
      tabId: tab.session.id,
      x1: 5,
      y1: 6,
      x2: 7,
      y2: 8,
    );
    ai.hoverPin(elsewhere);
    expect(ai.state.hoverFrame, isNull);
    expect(ai.workspace.activeDrawing?.session.id, other.session.id);
  });

  test('pinning the leftover pick records ids for the next send', () {
    final ai = controller();
    final tab = ai.workspace.newDocument();
    tab.session.edit('LINE', (transaction) {
      transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      );
    });
    final id = tab.document.entities.single.id;
    tab.selection.replace([id]);
    ai.pinSelection();
    expect(ai.state.pins, hasLength(1));
    expect(ai.state.pins.single.ids, [id]);
    expect(ai.state.pins.single.tabId, tab.session.id);
    final flattened = flattenComposerPins(ai.state.pins, 'offset these');
    expect(flattened, contains('#$id'));
    expect(flattened, contains('tab: ${tab.session.id}'));
    expect(flattened, contains(tab.session.id));
  });

  test('a second selection on the same drawing is its own pin', () {
    final ai = controller();
    final tab = ai.workspace.newDocument();
    tab.session.edit('LINE', (transaction) {
      transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      );
      transaction.add(
        const LineEntity(id: 1, start: Vec2(0, 2), end: Vec2(4, 2)),
      );
    });
    final first = tab.document.entities.first.id;
    final second = tab.document.entities.last.id;
    tab.selection.replace([first]);
    ai.pinSelection();
    tab.selection.replace([second]);
    ai.pinSelection();
    expect(ai.state.pins, hasLength(2));
    expect(ai.state.pins.first.ids, [first]);
    expect(ai.state.pins.last.ids, [second]);
    expect(ai.state.pins.map((pin) => pin.tabId).toSet(), {tab.session.id});
  });

  test('pins from two drawings keep their own tab ids', () {
    final ai = controller();
    final first = ai.workspace.newDocument(title: 'Alpha');
    first.session.edit('LINE', (transaction) {
      transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      );
    });
    final firstId = first.document.entities.single.id;
    first.selection.replace([firstId]);
    ai.pinSelection();

    final second = ai.workspace.newDocument(title: 'Beta');
    second.session.edit('LINE', (transaction) {
      transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(8, 0)),
      );
    });
    final secondId = second.document.entities.single.id;
    second.selection.replace([secondId]);
    ai.pinSelection();

    expect(ai.state.pins, hasLength(2));
    expect(ai.state.pins.map((pin) => pin.tabId).toSet(), {
      first.session.id,
      second.session.id,
    });
    ai.hoverEntities(ai.state.pins.first.ids, tabId: ai.state.pins.first.tabId);
    expect(ai.workspace.state.highlightIds, isEmpty);
    final flattened = flattenComposerPins(ai.state.pins, 'move them');
    expect(flattened, contains('tab: ${first.session.id}'));
    expect(flattened, contains('tab: ${second.session.id}'));
    expect(flattened, contains('Alpha'));
    expect(flattened, contains('Beta'));
  });

  test('a standalone @ token is the mention query', () {
    expect(composerAtMentionAt('@', 1)?.query, '');
    expect(composerAtMentionAt('see @Al', 7)?.query, 'Al');
    expect(composerAtMentionAt('email@x', 7), isNull);
    expect(composerAtMentionAt('@Sheet', 0), isNull);
  });

  test('pinning a drawing tab records tab= without dumping entities', () {
    final ai = controller();
    final tab = ai.workspace.newDocument(title: 'Sheet');
    tab.session.edit('LINE', (transaction) {
      transaction.add(
        const LineEntity(id: 0, start: Vec2.zero(), end: Vec2(4, 0)),
      );
    });
    ai.pinDrawing(tab);
    expect(ai.state.pins, hasLength(1));
    expect(ai.state.pins.single.kind, ComposerPinKind.drawing);
    expect(ai.state.pins.single.ids, isEmpty);
    expect(ai.state.pins.single.tabId, tab.session.id);
    final flattened = flattenComposerPins(ai.state.pins, 'how many lines');
    expect(flattened, contains('tab: ${tab.session.id}'));
    expect(flattened, contains('Sheet'));
    expect(flattened, isNot(contains('ids:')));
    expect(flattened.toLowerCase(), contains('do not dump'));

    final inline = flattenComposerPins(
      ai.state.pins,
      'how many lines in $composerMentionToken',
    );
    expect(inline, 'how many lines in @drawing[tab=${tab.session.id}]');
    expect(inline, isNot(contains('Pinned:')));
    expect(inline, isNot(contains('Sheet')));
  });

  test('closing a drawing drops its live pin', () {
    final ai = controller();
    final tab = ai.workspace.newDocument(title: 'Gone');
    ai.pinDrawing(tab);
    expect(ai.debugLivePins(), hasLength(1));
    expect(ai.workspace.closeSession(tab.session, force: true), isTrue);
    expect(ai.debugLivePins(), isEmpty);
    expect(ai.state.pins, hasLength(1));
  });
}
