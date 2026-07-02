import 'dart:convert';

import 'package:http/http.dart' as http;

import 'embedding_provider.dart';

/// Google Gemini embeddings (free tier available at aistudio.google.com).
class GeminiEmbeddingProvider extends EmbeddingProvider {
  final String apiKey;
  final String model;
  final http.Client _client;

  GeminiEmbeddingProvider({
    required this.apiKey,
    this.model = 'text-embedding-004',
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  String get name => 'Gemini $model';

  /// Key goes in a header, not the URL, so it never lands in request logs.
  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'x-goog-api-key': apiKey,
  };

  @override
  Future<List<double>> embed(String text) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:embedContent',
    );
    final response = await _client.post(
      uri,
      headers: _headers,
      body: jsonEncode({
        'model': 'models/$model',
        'content': {
          'parts': [
            {'text': text},
          ],
        },
      }),
    );
    if (response.statusCode != 200) {
      throw EmbeddingException(response.body, statusCode: response.statusCode);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final values = (json['embedding'] as Map<String, dynamic>)['values'];
    return (values as List).map((e) => (e as num).toDouble()).toList();
  }

  @override
  Future<List<List<double>>> embedBatch(List<String> texts) async {
    if (texts.isEmpty) return [];
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:batchEmbedContents',
    );
    final response = await _client.post(
      uri,
      headers: _headers,
      body: jsonEncode({
        'requests':
            texts
                .map(
                  (t) => {
                    'model': 'models/$model',
                    'content': {
                      'parts': [
                        {'text': t},
                      ],
                    },
                  },
                )
                .toList(),
      }),
    );
    if (response.statusCode != 200) {
      throw EmbeddingException(response.body, statusCode: response.statusCode);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return (json['embeddings'] as List)
        .map(
          (e) =>
              ((e as Map<String, dynamic>)['values'] as List)
                  .map((v) => (v as num).toDouble())
                  .toList(),
        )
        .toList();
  }
}
