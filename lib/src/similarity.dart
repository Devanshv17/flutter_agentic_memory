import 'dart:math' as math;

/// Cosine similarity between two vectors, in [-1, 1]. Returns 0 for
/// zero-magnitude vectors.
double cosineSimilarity(List<double> a, List<double> b) {
  if (a.length != b.length) {
    throw ArgumentError(
      'Vector dimensions differ: ${a.length} vs ${b.length}.',
    );
  }
  var dot = 0.0, magA = 0.0, magB = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
    magA += a[i] * a[i];
    magB += b[i] * b[i];
  }
  if (magA == 0 || magB == 0) return 0;
  return dot / (math.sqrt(magA) * math.sqrt(magB));
}
