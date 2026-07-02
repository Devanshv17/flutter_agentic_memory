import 'dart:convert';

import 'package:flutter_agentic_memory/flutter_agentic_memory.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('GeminiEmbeddingProvider', () {
    test('embed parses the values array', () async {
      final client = MockClient((request) async {
        expect(request.url.path, contains('text-embedding-004:embedContent'));
        // Key must travel in a header, never in the URL (avoids log leaks).
        expect(request.headers['x-goog-api-key'], 'k');
        expect(request.url.queryParameters.containsKey('key'), isFalse);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['content']['parts'][0]['text'], 'hello');
        return http.Response(
          jsonEncode({
            'embedding': {
              'values': [0.1, 0.2, 0.3],
            },
          }),
          200,
        );
      });
      final provider = GeminiEmbeddingProvider(apiKey: 'k', client: client);
      expect(await provider.embed('hello'), [0.1, 0.2, 0.3]);
      expect(provider.name, contains('text-embedding-004'));
    });

    test('embedBatch uses the batch endpoint and preserves order', () async {
      final client = MockClient((request) async {
        expect(request.url.path, contains('batchEmbedContents'));
        return http.Response(
          jsonEncode({
            'embeddings': [
              {
                'values': [1.0],
              },
              {
                'values': [2.0],
              },
            ],
          }),
          200,
        );
      });
      final provider = GeminiEmbeddingProvider(apiKey: 'k', client: client);
      expect(await provider.embedBatch(['a', 'b']), [
        [1.0],
        [2.0],
      ]);
    });

    test('embedBatch of empty list makes no request', () async {
      final client = MockClient((_) async => throw StateError('no call'));
      final provider = GeminiEmbeddingProvider(apiKey: 'k', client: client);
      expect(await provider.embedBatch([]), isEmpty);
    });

    test('non-200 throws EmbeddingException with status code', () async {
      final client = MockClient((_) async => http.Response('quota', 429));
      final provider = GeminiEmbeddingProvider(apiKey: 'k', client: client);
      expect(
        () => provider.embed('x'),
        throwsA(
          isA<EmbeddingException>().having(
            (e) => e.statusCode,
            'statusCode',
            429,
          ),
        ),
      );
    });
  });

  group('OpenAIEmbeddingProvider', () {
    test('embed sends bearer auth and parses data', () async {
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer sk-test');
        expect(request.url.toString(), 'https://api.openai.com/v1/embeddings');
        return http.Response(
          jsonEncode({
            'data': [
              {
                'index': 0,
                'embedding': [0.5, 0.6],
              },
            ],
          }),
          200,
        );
      });
      final provider = OpenAIEmbeddingProvider(
        apiKey: 'sk-test',
        client: client,
      );
      expect(await provider.embed('hi'), [0.5, 0.6]);
    });

    test('embedBatch sorts results by index', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': [
              {
                'index': 1,
                'embedding': [2.0],
              },
              {
                'index': 0,
                'embedding': [1.0],
              },
            ],
          }),
          200,
        ),
      );
      final provider = OpenAIEmbeddingProvider(apiKey: 'k', client: client);
      expect(await provider.embedBatch(['a', 'b']), [
        [1.0],
        [2.0],
      ]);
    });

    test('custom baseUrl is honoured (e.g. Azure/proxy)', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://proxy.local/v1/embeddings');
        return http.Response(
          jsonEncode({
            'data': [
              {
                'index': 0,
                'embedding': [1.0],
              },
            ],
          }),
          200,
        );
      });
      final provider = OpenAIEmbeddingProvider(
        apiKey: 'k',
        baseUrl: 'https://proxy.local/v1',
        client: client,
      );
      expect(await provider.embed('x'), [1.0]);
    });

    test('non-200 throws EmbeddingException', () async {
      final client = MockClient((_) async => http.Response('bad key', 401));
      final provider = OpenAIEmbeddingProvider(apiKey: 'k', client: client);
      expect(() => provider.embed('x'), throwsA(isA<EmbeddingException>()));
    });
  });
}
