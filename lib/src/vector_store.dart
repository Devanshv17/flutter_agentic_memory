import 'similarity.dart';

/// One embedded document in a [VectorStore].
class VectorRecord {
  final String id;
  final String text;
  final List<double> embedding;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  VectorRecord({
    required this.id,
    required this.text,
    required this.embedding,
    this.metadata = const {},
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'embedding': embedding,
        'metadata': metadata,
        'createdAt': createdAt.toIso8601String(),
      };

  factory VectorRecord.fromJson(Map<String, dynamic> json) => VectorRecord(
        id: json['id'] as String,
        text: json['text'] as String,
        embedding: (json['embedding'] as List)
            .map((e) => (e as num).toDouble())
            .toList(),
        metadata: Map<String, dynamic>.from(json['metadata'] as Map? ?? {}),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

/// A record with its similarity score for one query.
class VectorSearchResult {
  final VectorRecord record;

  /// Cosine similarity to the query, in [-1, 1] (1 = identical direction).
  final double score;
  const VectorSearchResult(this.record, this.score);

  @override
  String toString() =>
      'VectorSearchResult(${score.toStringAsFixed(3)}: ${record.text})';
}

/// Stores embedded documents and finds the nearest ones to a query vector.
abstract class VectorStore {
  Future<void> add(VectorRecord record);

  Future<void> addAll(List<VectorRecord> records) async {
    for (final r in records) {
      await add(r);
    }
  }

  /// Returns the [topK] records most similar to [queryEmbedding], sorted by
  /// score descending. [minScore] drops weak matches; [filter] restricts
  /// candidates by metadata (all pairs must match).
  Future<List<VectorSearchResult>> search(
    List<double> queryEmbedding, {
    int topK = 5,
    double minScore = -1.0,
    Map<String, dynamic>? filter,
  });

  Future<VectorRecord?> get(String id);
  Future<void> delete(String id);

  /// Deletes every record matching [test] (e.g. all records of one session).
  Future<void> deleteWhere(bool Function(VectorRecord record) test);

  Future<void> clear();
  Future<int> count();
}

/// Brute-force in-memory vector store using cosine similarity.
///
/// Perfectly fast for on-device scale (thousands of records).
class InMemoryVectorStore implements VectorStore {
  final _records = <String, VectorRecord>{};

  @override
  Future<void> add(VectorRecord record) async => _records[record.id] = record;

  @override
  Future<void> addAll(List<VectorRecord> records) async {
    for (final r in records) {
      _records[r.id] = r;
    }
  }

  @override
  Future<List<VectorSearchResult>> search(
    List<double> queryEmbedding, {
    int topK = 5,
    double minScore = -1.0,
    Map<String, dynamic>? filter,
  }) async {
    return searchRecords(_records.values, queryEmbedding,
        topK: topK, minScore: minScore, filter: filter);
  }

  @override
  Future<VectorRecord?> get(String id) async => _records[id];

  @override
  Future<void> delete(String id) async => _records.remove(id);

  @override
  Future<void> deleteWhere(bool Function(VectorRecord record) test) async {
    _records.removeWhere((_, record) => test(record));
  }

  @override
  Future<void> clear() async => _records.clear();

  @override
  Future<int> count() async => _records.length;
}

/// Shared brute-force scoring used by the built-in stores.
List<VectorSearchResult> searchRecords(
  Iterable<VectorRecord> records,
  List<double> queryEmbedding, {
  int topK = 5,
  double minScore = -1.0,
  Map<String, dynamic>? filter,
}) {
  final results = <VectorSearchResult>[];
  for (final record in records) {
    if (filter != null &&
        filter.entries.any((e) => record.metadata[e.key] != e.value)) {
      continue;
    }
    final score = cosineSimilarity(queryEmbedding, record.embedding);
    if (score >= minScore) results.add(VectorSearchResult(record, score));
  }
  results.sort((a, b) => b.score.compareTo(a.score));
  return results.take(topK).toList();
}
