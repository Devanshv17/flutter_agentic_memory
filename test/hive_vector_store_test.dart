import 'dart:io';

import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDir;
  late HiveVectorStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_vs_test');
    Hive.init(tempDir.path);
    store = await HiveVectorStore.open('test_box');
  });

  tearDown(() async {
    await store.close();
    await Hive.deleteBoxFromDisk('test_box');
    await tempDir.delete(recursive: true);
  });

  VectorRecord rec(
    String id,
    List<double> e, {
    Map<String, dynamic> meta = const {},
  }) => VectorRecord(id: id, text: id, embedding: e, metadata: meta);

  test('add, get, search, delete, count', () async {
    await store.addAll([
      rec('a', [1, 0]),
      rec('b', [0, 1]),
    ]);
    expect(await store.count(), 2);
    expect((await store.get('a'))!.embedding, [1.0, 0.0]);

    final results = await store.search([1, 0], topK: 1);
    expect(results.single.record.id, 'a');

    await store.delete('a');
    expect(await store.count(), 1);
  });

  test('records persist across close/reopen', () async {
    await store.add(rec('keep', [0.5, 0.5], meta: {'sessionId': 's'}));
    await store.close();

    store = await HiveVectorStore.open('test_box');
    final restored = await store.get('keep');
    expect(restored, isNotNull);
    expect(restored!.metadata['sessionId'], 's');
  });

  test('deleteWhere removes by metadata', () async {
    await store.addAll([
      rec('a', [1, 0], meta: {'sessionId': 'one'}),
      rec('b', [1, 0], meta: {'sessionId': 'two'}),
    ]);
    await store.deleteWhere((r) => r.metadata['sessionId'] == 'one');
    expect(await store.count(), 1);
    expect(await store.get('b'), isNotNull);
  });

  test('clear empties the box', () async {
    await store.add(rec('a', [1, 0]));
    await store.clear();
    expect(await store.count(), 0);
  });
}
