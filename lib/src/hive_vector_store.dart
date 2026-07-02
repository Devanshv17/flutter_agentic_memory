import 'dart:convert';

import 'package:hive/hive.dart';

import 'vector_store.dart';

/// Persistent vector store backed by Hive — records survive app restarts.
///
/// Call [HiveVectorStore.open] once (after `Hive.initFlutter()` /
/// `Hive.init(path)` in tests):
///
/// ```dart
/// await Hive.initFlutter();
/// final store = await HiveVectorStore.open('agent_memory');
/// ```
class HiveVectorStore implements VectorStore {
  final Box<String> _box;

  HiveVectorStore._(this._box);

  /// Opens (or creates) the Hive box named [boxName].
  static Future<HiveVectorStore> open(String boxName) async {
    final box = await Hive.openBox<String>(boxName);
    return HiveVectorStore._(box);
  }

  @override
  Future<void> add(VectorRecord record) =>
      _box.put(record.id, jsonEncode(record.toJson()));

  @override
  Future<void> addAll(List<VectorRecord> records) =>
      _box.putAll({for (final r in records) r.id: jsonEncode(r.toJson())});

  @override
  Future<List<VectorSearchResult>> search(
    List<double> queryEmbedding, {
    int topK = 5,
    double minScore = -1.0,
    Map<String, dynamic>? filter,
  }) async {
    final records = _box.values.map(
      (s) => VectorRecord.fromJson(jsonDecode(s) as Map<String, dynamic>),
    );
    return searchRecords(
      records,
      queryEmbedding,
      topK: topK,
      minScore: minScore,
      filter: filter,
    );
  }

  @override
  Future<VectorRecord?> get(String id) async {
    final raw = _box.get(id);
    if (raw == null) return null;
    return VectorRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> delete(String id) => _box.delete(id);

  @override
  Future<void> deleteWhere(bool Function(VectorRecord record) test) async {
    final doomed = <dynamic>[];
    for (final key in _box.keys) {
      final record = VectorRecord.fromJson(
        jsonDecode(_box.get(key)!) as Map<String, dynamic>,
      );
      if (test(record)) doomed.add(key);
    }
    await _box.deleteAll(doomed);
  }

  @override
  Future<void> clear() => _box.clear();

  @override
  Future<int> count() async => _box.length;

  /// Closes the underlying box.
  Future<void> close() => _box.close();
}
