import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';
import 'package:flutter_test/flutter_test.dart';

VectorRecord rec(
  String id,
  List<double> e, {
  String text = '',
  Map<String, dynamic> meta = const {},
}) => VectorRecord(
  id: id,
  text: text.isEmpty ? id : text,
  embedding: e,
  metadata: meta,
);

void main() {
  group('cosineSimilarity', () {
    test('identical direction = 1, orthogonal = 0, opposite = -1', () {
      expect(cosineSimilarity([1, 0], [2, 0]), closeTo(1, 1e-9));
      expect(cosineSimilarity([1, 0], [0, 1]), closeTo(0, 1e-9));
      expect(cosineSimilarity([1, 0], [-1, 0]), closeTo(-1, 1e-9));
    });

    test('zero vector returns 0', () {
      expect(cosineSimilarity([0, 0], [1, 1]), 0);
    });

    test('dimension mismatch throws', () {
      expect(() => cosineSimilarity([1], [1, 2]), throwsArgumentError);
    });
  });

  group('InMemoryVectorStore', () {
    late InMemoryVectorStore store;
    setUp(() => store = InMemoryVectorStore());

    test('add / get / count / delete / clear', () async {
      await store.add(rec('a', [1, 0]));
      await store.addAll([
        rec('b', [0, 1]),
        rec('c', [1, 1]),
      ]);
      expect(await store.count(), 3);
      expect((await store.get('a'))!.id, 'a');
      await store.delete('b');
      expect(await store.count(), 2);
      await store.clear();
      expect(await store.count(), 0);
    });

    test('add with same id overwrites', () async {
      await store.add(rec('a', [1, 0], text: 'one'));
      await store.add(rec('a', [0, 1], text: 'two'));
      expect(await store.count(), 1);
      expect((await store.get('a'))!.text, 'two');
    });

    test('search returns nearest first, capped at topK', () async {
      await store.addAll([
        rec('exact', [1, 0]),
        rec('close', [0.9, 0.1]),
        rec('far', [0, 1]),
      ]);
      final results = await store.search([1, 0], topK: 2);
      expect(results.map((r) => r.record.id), ['exact', 'close']);
      expect(results.first.score, closeTo(1, 1e-9));
    });

    test('minScore filters weak matches', () async {
      await store.addAll([
        rec('good', [1, 0]),
        rec('bad', [0, 1]),
      ]);
      final results = await store.search([1, 0], minScore: 0.5);
      expect(results.map((r) => r.record.id), ['good']);
    });

    test('metadata filter restricts candidates', () async {
      await store.addAll([
        rec('s1', [1, 0], meta: {'sessionId': 'one'}),
        rec('s2', [1, 0], meta: {'sessionId': 'two'}),
      ]);
      final results = await store.search([1, 0], filter: {'sessionId': 'two'});
      expect(results.map((r) => r.record.id), ['s2']);
    });

    test('deleteWhere removes matching records', () async {
      await store.addAll([
        rec('s1', [1, 0], meta: {'sessionId': 'one'}),
        rec('s2', [1, 0], meta: {'sessionId': 'two'}),
      ]);
      await store.deleteWhere((r) => r.metadata['sessionId'] == 'one');
      expect(await store.count(), 1);
      expect(await store.get('s2'), isNotNull);
    });
  });

  group('VectorRecord JSON', () {
    test('round-trips', () {
      final original = VectorRecord(
        id: 'x',
        text: 'hello',
        embedding: [0.1, 0.2],
        metadata: {'role': 'user'},
      );
      final restored = VectorRecord.fromJson(original.toJson());
      expect(restored.id, 'x');
      expect(restored.text, 'hello');
      expect(restored.embedding, [0.1, 0.2]);
      expect(restored.metadata['role'], 'user');
    });
  });
}
