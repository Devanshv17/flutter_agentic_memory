/// flutter_agentic_memory — semantic memory for Flutter AI agents.
///
/// Embeddings (Gemini / OpenAI / your own), on-device vector search, and a
/// drop-in [SemanticMemory] store that gives flutter_agentic agents
/// long-term recall by meaning, not just chronology.
///
/// ```dart
/// import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';
/// ```
library;

export 'src/embedding_provider.dart';
export 'src/gemini_embedding_provider.dart';
export 'src/hive_vector_store.dart';
export 'src/openai_embedding_provider.dart';
export 'src/semantic_memory.dart';
export 'src/similarity.dart';
export 'src/vector_store.dart';
