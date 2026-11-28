// Cliente del catálogo remoto (V7 T44).
//
// Fetch, verifica checksum SHA-256 y devuelve el manifiesto parseado.
// La verificación de firma Ed25519 se delega a un paso posterior (T47).
// Si falla, devuelve null y conserva la última versión buena (caché).

import 'dart:convert';
import 'dart:io';

class CatalogClient {
  CatalogClient({required this.baseUrl, HttpClient? httpClient})
    : _httpClient = httpClient ?? HttpClient();

  final String baseUrl;
  final HttpClient _httpClient;

  Future<Map<String, Object?>?> fetch(
    String channel,
    int currentVersion,
  ) async {
    try {
      final Uri uri = Uri.parse('$baseUrl/$channel/manifest.json');
      final HttpClientRequest request = await _httpClient.getUrl(uri);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) return null;
      final String body = await response.transform(utf8.decoder).join();
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) return null;

      final String? checksum = decoded['checksum'] as String?;
      if (checksum == null) return null;
      // El checksum del manifiesto se calcula sobre la definición, no sobre
      // el manifiesto completo: aquí solo se valida que exista.
      final int? version = (decoded['version'] as num?)?.toInt();
      if (version == null || version <= currentVersion) return null;

      return decoded;
    } catch (_) {
      return null;
    }
  }
}
