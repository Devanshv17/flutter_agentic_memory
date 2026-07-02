# Changelog

## [0.1.0] — 2026-07-02

Initial release.

- `EmbeddingProvider` interface with `GeminiEmbeddingProvider` (embedContent + batch endpoint) and `OpenAIEmbeddingProvider` (custom `baseUrl` supported).
- `VectorStore` interface with cosine-similarity search (`topK`, `minScore`, metadata `filter`), `deleteWhere`.
- `InMemoryVectorStore` (ephemeral) and `HiveVectorStore` (persistent, survives app restarts).
- `SemanticMemory` — a drop-in flutter_agentic `MemoryStore` that embeds conversation turns and adds `recall(query)` and `buildContext(query)` for meaning-based long-term memory.
- `cosineSimilarity` utility.
