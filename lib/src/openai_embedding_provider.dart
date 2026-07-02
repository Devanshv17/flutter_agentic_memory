import 'dart:convert';

import 'package:http/http.dart' as http;

import 'embedding_provider.dart';

/// OpenAI embeddings (text-embedding-3-small by default).
class OpenAIEmbeddingProvider extends EmbeddingProvider {
  final String apiKey;
  final String model;
  final String baseUrl;
  final http.Client _client;

  OpenAIEmbeddingProvider({
    required this.apiKey,
    this.model = 'text-embedding-3-small',
    this.baseUrl = 'https://api.openai.com/v1',
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  String get name => 'OpenAI $model';

  @override
  Future<List<double>> embed(String text) async =>
      (await embedBatch([text])).first;

  @override
  Future<List<List<double>>> embedBatch(List<String> texts) async {
    if (texts.isEmpty) return [];
    final response = await _client.post(
      Uri.parse('$baseUrl/embeddings'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: jsonEncode({'model': model, 'input': texts}),
    );
    if (response.statusCode != 200) {
      throw EmbeddingException(response.body, statusCode: response.statusCode);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final data =
        (json['data'] as List)..sort(
          (a, b) => ((a as Map)['index'] as int).compareTo(
            (b as Map)['index'] as int,
          ),
        );
    return data
        .map(
          (e) =>
              ((e as Map<String, dynamic>)['embedding'] as List)
                  .map((v) => (v as num).toDouble())
                  .toList(),
        )
        .toList();
  }
}
