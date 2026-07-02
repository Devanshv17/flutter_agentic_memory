/// Turns text into a vector. Implement this to plug in any embedding model
/// (cloud API or on-device).
abstract class EmbeddingProvider {
  /// Human-readable name, e.g. "Gemini text-embedding-004".
  String get name;

  /// Embeds a single text.
  Future<List<double>> embed(String text);

  /// Embeds many texts. Override for providers with a batch endpoint;
  /// the default just loops.
  Future<List<List<double>>> embedBatch(List<String> texts) async {
    final out = <List<double>>[];
    for (final t in texts) {
      out.add(await embed(t));
    }
    return out;
  }
}

/// Thrown when an embedding request fails.
class EmbeddingException implements Exception {
  final String message;
  final int? statusCode;
  const EmbeddingException(this.message, {this.statusCode});

  @override
  String toString() => 'EmbeddingException($statusCode): $message';
}
