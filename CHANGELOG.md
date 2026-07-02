## [0.2.0] — 2026-07-02

### Changed
- Updated `flutter_agentic` dependency to `^2.0.0`; all `Genesis*` identifiers in the core are now `Agentic*` (e.g. `AgenticAgent`, `AgenticTool`).

---

# Changelog

## [0.1.1] — 2026-07-02

- Security hardening: the Gemini API key is now sent in the `x-goog-api-key` header instead of the URL query string, so it can no longer leak into request logs.
- Formatted with `dart format` for full pub.dev static-analysis score.

## [0.1.0] — 2026-07-02

Initial release.

- `EmbeddingProvider` interface with `GeminiEmbeddingProvider` (embedContent + batch endpoint) and `OpenAIEmbeddingProvider` (custom `baseUrl` supported).
- `VectorStore` interface with cosine-similarity search (`topK`, `minScore`, metadata `filter`), `deleteWhere`.
- `InMemoryVectorStore` (ephemeral) and `HiveVectorStore` (persistent, survives app restarts).
- `SemanticMemory` — a drop-in flutter_agentic `MemoryStore` that embeds conversation turns and adds `recall(query)` and `buildContext(query)` for meaning-based long-term memory.
- `cosineSimilarity` utility.
