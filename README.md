# flutter_agentic_memory — Semantic Memory for Flutter AI Agents

[![pub package](https://img.shields.io/pub/v/flutter_agentic_memory.svg)](https://pub.dev/packages/flutter_agentic_memory)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**Give your Flutter AI agent long-term memory.** Embeddings (Gemini, OpenAI, or your own), on-device vector search with cosine similarity, persistent storage via Hive, and a drop-in `SemanticMemory` store for [flutter_agentic](https://pub.dev/packages/flutter_agentic) agents that recalls past conversation by *meaning*, not just recency.

👉 **[View on pub.dev](https://pub.dev/packages/flutter_agentic_memory)** · [API docs](https://pub.dev/documentation/flutter_agentic_memory/latest/) · [GitHub](https://github.com/Devanshv17/flutter_agentic_memory)

Part of the **flutter_agentic** family: [flutter_agentic](https://pub.dev/packages/flutter_agentic) (core SDK) · [flutter_agentic_graph](https://pub.dev/packages/flutter_agentic_graph) · [flutter_agentic_ui](https://pub.dev/packages/flutter_agentic_ui) · [flutter_agentic_tools](https://pub.dev/packages/flutter_agentic_tools)

---

## Installation

```yaml
dependencies:
  flutter_agentic_memory: ^0.1.1
```

## Quick start — agent that remembers

```dart
import 'package:flutter_agentic/flutter_agentic.dart';
import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';

final memory = SemanticMemory(
  embedder: GeminiEmbeddingProvider(apiKey: 'YOUR_KEY'), // free tier works
  vectors: InMemoryVectorStore(),
);

final agent = GenesisAgent(
  provider: GeminiProvider(apiKey: 'YOUR_KEY'),
  memory: memory, // drop-in MemoryStore — nothing else changes
);

await agent.chat('Remember: I am vegetarian and allergic to peanuts.');
// ...hundreds of turns later:
final recalled = await memory.recall('default', 'what should I cook tonight?');
// → "Remember: I am vegetarian and allergic to peanuts." (score 0.87)
```

## Prompt-ready context windows

`buildContext` assembles the last N messages **plus** older messages relevant to the current query — the standard fix for context windows that can't hold the whole conversation:

```dart
final window = await memory.buildContext(
  'default',
  userInput,
  recentCount: 6,    // always keep the recent tail
  relevantCount: 4,  // plus up to 4 semantically recalled older messages
);
```

## Vector stores

| Store | Persistence | Use case |
|---|---|---|
| `InMemoryVectorStore` | session only | tests, ephemeral chat |
| `HiveVectorStore` | on-device, survives restarts | production apps |

```dart
await Hive.initFlutter();
final vectors = await HiveVectorStore.open('agent_memory');
```

Both support `search(topK:, minScore:, filter:)`, metadata filtering, and `deleteWhere`. Implement `VectorStore` to back it with sqlite-vec, ObjectBox, or a server.

## Embedding providers

```dart
GeminiEmbeddingProvider(apiKey: '...')                 // text-embedding-004
OpenAIEmbeddingProvider(apiKey: '...')                 // text-embedding-3-small
OpenAIEmbeddingProvider(apiKey: '...', baseUrl: '...') // Azure / proxy / local
```

Implement `EmbeddingProvider` (one method) to plug in any other model — including on-device embedders.

## Direct vector search (RAG building block)

You don't need `SemanticMemory` to use the primitives:

```dart
final store = InMemoryVectorStore();
await store.add(VectorRecord(
  id: 'doc1',
  text: 'Flutter widgets are built with composition.',
  embedding: await embedder.embed('Flutter widgets are built with composition.'),
  metadata: {'source': 'docs'},
));

final hits = await store.search(await embedder.embed('how do widgets work?'),
    topK: 3, minScore: 0.5);
```

## License

MIT — see [LICENSE](LICENSE).
