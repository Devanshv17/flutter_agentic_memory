import 'package:flutter_agentic/flutter_agentic.dart';
import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministic "embedder": maps texts onto 3 topic axes by keyword so
/// similarity behaves predictably in tests.
class FakeEmbedder extends EmbeddingProvider {
  int calls = 0;

  @override
  String get name => 'fake';

  @override
  Future<List<double>> embed(String text) async {
    calls++;
    final t = text.toLowerCase();
    double axis(List<String> words) => words.any(t.contains) ? 1.0 : 0.0;
    final v = [
      axis(['food', 'pizza', 'vegetarian', 'eat']),
      axis(['code', 'flutter', 'dart', 'bug']),
      axis(['travel', 'tokyo', 'flight', 'trip']),
    ];
    // Avoid zero vectors for unrelated text.
    return v.every((x) => x == 0) ? [0.01, 0.01, 0.01] : v;
  }
}

void main() {
  late FakeEmbedder embedder;
  late SemanticMemory memory;

  setUp(() {
    embedder = FakeEmbedder();
    memory = SemanticMemory(embedder: embedder, vectors: InMemoryVectorStore());
  });

  test(
    'append stores chronologically and embeds user/assistant messages',
    () async {
      await memory.append('s', Message.user('I am vegetarian'));
      await memory.append('s', Message.assistant('Noted, no meat.'));
      await memory.append(
        's',
        Message.system('You are helpful'),
      ); // not embedded
      await memory.append('s', Message.tool('calc', '{"x":1}')); // not embedded

      final history = await memory.load('s');
      expect(history.length, 4);
      expect(embedder.calls, 2);
    },
  );

  test('recall finds semantically related messages, best first', () async {
    await memory.append('s', Message.user('I am vegetarian and love pizza'));
    await memory.append('s', Message.user('My Flutter build has a bug'));
    await memory.append('s', Message.user('Booking a flight to Tokyo'));

    final recalled = await memory.recall('s', 'what food do I eat?');
    expect(recalled.first.message.content, contains('vegetarian'));
    expect(recalled.first.score, greaterThan(0.9));
  });

  test('recall is scoped to the session', () async {
    await memory.append('a', Message.user('I love pizza'));
    await memory.append('b', Message.user('pizza pizza pizza'));

    final recalled = await memory.recall('a', 'food');
    expect(recalled.length, 1);
    expect(recalled.single.message.content, 'I love pizza');
  });

  test('recall reconstructs message roles', () async {
    await memory.append('s', Message.assistant('Try eating more vegetables'));
    final recalled = await memory.recall('s', 'food');
    expect(recalled.single.message.role, MessageRole.assistant);
  });

  test('clear wipes both chronological history and vectors', () async {
    await memory.append('s', Message.user('I love pizza'));
    await memory.clear('s');
    expect(await memory.load('s'), isEmpty);
    expect(await memory.recall('s', 'food'), isEmpty);
  });

  test('save replaces history and re-embeds', () async {
    await memory.append('s', Message.user('I love pizza'));
    await memory.save('s', [Message.user('Flutter code only')]);
    final recalled = await memory.recall('s', 'pizza food', minScore: 0.9);
    expect(recalled, isEmpty);
    final code = await memory.recall('s', 'dart bug');
    expect(code.single.message.content, 'Flutter code only');
  });

  test('short messages are not embedded', () async {
    await memory.append('s', Message.user('ok'));
    expect(embedder.calls, 0);
  });

  test(
    'buildContext returns recent tail plus relevant older messages',
    () async {
      // Old, semantically relevant message…
      await memory.append('s', Message.user('Remember: I am vegetarian'));
      // …buried under unrelated turns.
      for (var i = 0; i < 6; i++) {
        await memory.append('s', Message.user('Flutter bug number $i in code'));
      }

      final context = await memory.buildContext(
        's',
        'suggest food for dinner',
        recentCount: 4,
        relevantCount: 2,
      );

      // Relevant old message surfaced, placed before the recent window.
      expect(context.first.content, contains('vegetarian'));
      // Recent window preserved at the end.
      expect(context.last.content, contains('number 5'));
      expect(context.length, 5);
    },
  );

  test(
    'buildContext does not duplicate messages already in the window',
    () async {
      await memory.append('s', Message.user('I love pizza'));
      final context = await memory.buildContext('s', 'pizza', recentCount: 5);
      expect(context.length, 1);
    },
  );

  test('works end-to-end as a AgenticAgent memory store', () async {
    final agent = AgenticAgent(
      provider: _EchoProvider(),
      memory: memory,
      sessionId: 'chat',
    );
    await agent.chat('I am vegetarian');
    final recalled = await memory.recall('chat', 'food preferences');
    expect(recalled, isNotEmpty);
  });
}

class _EchoProvider implements LlmProvider {
  @override
  String get name => 'echo';

  @override
  Future<ProviderResult> complete({
    required List<Message> messages,
    List<AgenticTool> tools = const [],
    double temperature = 0.7,
  }) async => TextResult('ok, noted');

  @override
  Stream<String> stream({
    required List<Message> messages,
    double temperature = 0.7,
  }) async* {
    yield 'ok';
  }
}
