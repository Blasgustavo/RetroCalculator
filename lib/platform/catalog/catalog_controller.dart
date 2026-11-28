// Controlador del catálogo remoto (V7 T45-T48).
//
// Aplica un manifiesto validado al diseño en memoria; si falla, conserva la
// última versión buena. El sondeo y el rollback viven en capas superiores.

import 'dart:convert';

class CatalogController {
  CatalogController();

  Map<String, Object?>? _current;
  Map<String, Object?>? get current => _current;

  /// Aplica [manifest] si es válido; devuelve true si se aplicó.
  bool apply(Map<String, Object?> manifest) {
    if (manifest['version'] is! num) return false;
    if (manifest['channel'] is! String) return false;
    // Conservar la versión anterior si la nueva es menor.
    final int newVersion = (manifest['version'] as num).toInt();
    final int oldVersion = (_current?['version'] as num?)?.toInt() ?? 0;
    if (oldVersion != 0 && newVersion <= oldVersion) {
      return false;
    }
    _current = Map<String, Object?>.from(manifest);
    return true;
  }

  /// Restaura la última versión buena desde una cadena JSON (caché).
  bool restore(String cachedJson) {
    try {
      final Object? decoded = jsonDecode(cachedJson);
      if (decoded is Map<String, Object?>) {
        _current = decoded;
        return true;
      }
    } catch (_) {}
    return false;
  }

  String? serialize() => _current == null ? null : jsonEncode(_current);
}
