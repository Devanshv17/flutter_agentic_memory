import 'package:flutter_agentic/flutter_agentic.dart';

import 'embedding_provider.dart';
import 'vector_store.dart';

/// A message recalled by semantic search, with its similarity score.
class RecalledMessage {
  final Message message;
  final double score;
  const RecalledMessage(this.message, this.score);

  @override
  String toString() => '(${score.toStringAsFixed(3)}) $message';
}

/// Long-term semantic memory for agents.
///
/// A drop-in [MemoryStore]: chronological history is delegated to [base]
/// (any store — `InMemoryStore`, `HiveMemoryStore`, …) while every appended
/// user/assistant message is also embedded into [vectors]. Later, [recall]
/// finds old messages by meaning, and [buildContext] assembles a prompt
/// window of recent + relevant history.
///
/// ```dart
/// final memory = SemanticMemory(
///   embedder: GeminiEmbeddingProvider(apiKey: '...'),
///   vectors: InMemoryVectorStore(),
/// );
///
/// final agent = AgenticAgent(provider: provider, memory: memory);
/// // ...many turns later:
/// final related = await memory.recall('default', 'my dietary preferences');
/// ```
class SemanticMemory implements MemoryStore {
  final MemoryStore base;
  final VectorStore vectors;
  final EmbeddingProvider embedder;

  /// Roles that get embedded (system/tool messages rarely help recall).
  final Set<MessageRole> embedRoles;

  /// Messages shorter than this are stored chronologically but not embedded.
  final int minCharsToEmbed;

  int _seq = 0;

  SemanticMemory({
    required this.embedder,
    required this.vectors,
    MemoryStore? base,
    this.embedRoles = const {MessageRole.user, MessageRole.assistant},
    this.minCharsToEmbed = 3,
  }) : base = base ?? InMemoryStore();

  // ── MemoryStore ─────────────────────────────────────────────────────────

  @override
  Future<List<Message>> load(String sessionId) => base.load(sessionId);

  @override
  Future<void> append(String sessionId, Message message) async {
    await base.append(sessionId, message);
    await _embedMessage(sessionId, message);
  }

  @override
  Future<void> save(String sessionId, List<Message> messages) async {
    await base.save(sessionId, messages);
    await vectors.deleteWhere((r) => r.metadata['sessionId'] == sessionId);
    for (final m in messages) {
      await _embedMessage(sessionId, m);
    }
  }

  @override
  Future<void> clear(String sessionId) async {
    await base.clear(sessionId);
    await vectors.deleteWhere((r) => r.metadata['sessionId'] == sessionId);
  }

  // ── Semantic recall ─────────────────────────────────────────────────────

  /// Finds past messages in [sessionId] that are semantically similar to
  /// [query], best match first.
  Future<List<RecalledMessage>> recall(
    String sessionId,
    String query, {
    int topK = 5,
    double minScore = 0.0,
  }) async {
    final queryEmbedding = await embedder.embed(query);
    final results = await vectors.search(
      queryEmbedding,
      topK: topK,
      minScore: minScore,
      filter: {'sessionId': sessionId},
    );
    return results.map((r) {
      final role = MessageRole.values.byName(
        r.record.metadata['role'] as String,
      );
      final message = switch (role) {
        MessageRole.user => Message.user(r.record.text),
        MessageRole.assistant => Message.assistant(r.record.text),
        MessageRole.system => Message.system(r.record.text),
        MessageRole.tool => Message.tool(
          r.record.metadata['toolName'] as String? ?? 'tool',
          r.record.text,
        ),
      };
      return RecalledMessage(message, r.score);
    }).toList();
  }

  /// Builds a prompt-ready context window: the last [recentCount] messages
  /// plus up to [relevantCount] older messages recalled for [query],
  /// de-duplicated and in original chronological order.
  Future<List<Message>> buildContext(
    String sessionId,
    String query, {
    int recentCount = 6,
    int relevantCount = 4,
    double minScore = 0.3,
  }) async {
    final history = await base.load(sessionId);
    final recent =
        history.length <= recentCount
            ? history
            : history.sublist(history.length - recentCount);
    final recentSet = recent.map((m) => '${m.role.name}:${m.content}').toSet();

    final recalled = await recall(
      sessionId,
      query,
      topK: relevantCount + recentCount,
      minScore: minScore,
    );
    final extra =
        recalled
            .where(
              (r) =>
                  !recentSet.contains(
                    '${r.message.role.name}:${r.message.content}',
                  ),
            )
            .take(relevantCount)
            .map((r) => r.message)
            .toList();

    // Keep chronological order: recalled messages are older than the window.
    final ordered = <Message>[];
    for (final m in history) {
      final key = '${m.role.name}:${m.content}';
      if (extra.any((e) => '${e.role.name}:${e.content}' == key)) {
        ordered.add(m);
        extra.removeWhere((e) => '${e.role.name}:${e.content}' == key);
      }
    }
    return [...ordered, ...recent];
  }

  Future<void> _embedMessage(String sessionId, Message message) async {
    if (!embedRoles.contains(message.role)) return;
    if (message.content.trim().length < minCharsToEmbed) return;
    final embedding = await embedder.embed(message.content);
    await vectors.add(
      VectorRecord(
        id: '$sessionId::${_seq++}::${DateTime.now().microsecondsSinceEpoch}',
        text: message.content,
        embedding: embedding,
        metadata: {
          'sessionId': sessionId,
          'role': message.role.name,
          if (message.toolName != null) 'toolName': message.toolName,
        },
      ),
    );
  }
}
