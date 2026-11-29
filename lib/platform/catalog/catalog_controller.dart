// Controlador del catálogo remoto (V7 T45-T48).
//
// Aplica un manifiesto validado al diseño en memoria; si falla, conserva la
// última versión buena. El sondeo y el rollback viven en capas superiores.

import 'dart:async';
import 'dart:convert';

class CatalogController {
  CatalogController();

  Map<String, Object?>? _current;
  Map<String, Object?>? get current => _current;

  Timer? _pollTimer;
  String? _feedback;

  /// Mensaje discreto de feedback (T48).
  String? get feedback => _feedback;

  /// Aplica [manifest] si es válido; devuelve true si se aplicó.
  bool apply(Map<String, Object?> manifest) {
    if (manifest['version'] is! num) {
      _feedback = 'Catálogo rechazado: versión inválida';
      return false;
    }
    if (manifest['channel'] is! String) {
      _feedback = 'Catálogo rechazado: canal inválido';
      return false;
    }
    final int newVersion = (manifest['version'] as num).toInt();
    final int oldVersion = (_current?['version'] as num?)?.toInt() ?? 0;
    if (oldVersion != 0 && newVersion <= oldVersion) {
      _feedback = 'Catálogo v$newVersion no es más reciente';
      return false;
    }
    _current = Map<String, Object?>.from(manifest);
    _feedback = 'Catálogo v$newVersion aplicado';
    return true;
  }

  /// Restaura la última versión buena desde una cadena JSON (caché).
  bool restore(String cachedJson) {
    try {
      final Object? decoded = jsonDecode(cachedJson);
      if (decoded is Map<String, Object?>) {
        _current = decoded;
        _feedback = 'Catálogo restaurado desde caché';
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Rollback: descarta el manifiesto actual y vuelve a la caché (T47).
  bool rollback(String cachedJson) => restore(cachedJson);

  /// Sondeo periódico (T46): invoca [fetch] cada [interval].
  void startPolling(
    Duration interval,
    Future<Map<String, Object?>?> Function() fetch,
  ) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(interval, (_) async {
      final Map<String, Object?>? manifest = await fetch();
      if (manifest != null) apply(manifest);
    });
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  String? serialize() => _current == null ? null : jsonEncode(_current);

  void dispose() => stopPolling();
}
