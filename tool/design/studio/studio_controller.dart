// Estado en memoria del RetroDesign Studio (T21, plan V4).
//
// `StudioController` es el único dueño del documento abierto: la paleta, el
// canvas, el panel de capas y el inspector leen de aquí y escuchan sus
// cambios. No conoce widgets ni red: los slices siguientes (capas
// reordenables, inspector, undo/redo y persistencia) se añaden como métodos
// nuevos sobre este mismo estado, sin romper este contrato.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:crypto/crypto.dart' show sha256;
import 'package:retro_calculator/core/design_system/token_validation.dart'
    show colorKeys, minValues, minTouchTarget, validateTokens;

import '../artifacts.dart' show designNodeToJson;
import '../schema.dart';
import '../validate.dart' show ValidationIssue;
import 'package:retro_calculator/core/errors/calculator_exception.dart';
import 'package:retro_calculator/features/calculator/domain/capabilities/basic_capability.dart';
import 'package:retro_calculator/features/calculator/domain/capabilities/capability.dart';
import 'package:retro_calculator/features/calculator/domain/capabilities/scientific_capability.dart';
import 'package:retro_calculator/features/calculator/domain/engine/angle_mode.dart';
import 'package:retro_calculator/features/calculator/domain/engine/ast.dart';
import 'package:retro_calculator/features/calculator/domain/engine/evaluator.dart';
import 'package:retro_calculator/features/calculator/domain/engine/lexer.dart';
import 'package:retro_calculator/features/calculator/domain/engine/parser.dart';
import 'package:retro_calculator/features/calculator/domain/engine/token.dart';
import 'studio_apply.dart' show StudioApplyResult, applyStudioDocument;
import 'studio_formula_validation.dart';
import 'studio_geometry.dart';
import 'studio_persistence.dart'
    show StudioSaveResult, loadStudioDocumentFromDisk, saveStudioDocument;

/// Ruta relativa al directorio de trabajo (la raíz del proyecto cuando se
/// lanza con `flutter run -t tool/design/studio/main.dart`).
const String studioDefaultDesignPath = 'design/app.design.json';

/// Propiedades del nodo que el inspector puede editar, en el orden de los
/// campos. Lista declarada: no se hardcodea en la UI.
const List<String> studioEditableNodeProperties = <String>[
  'key',
  'titleKey',
  'when',
  'value',
  'height',
  'alignment',
];

const Set<String> studioStringNodeProperties = <String>{
  'key',
  'titleKey',
  'when',
  'alignment',
};

const Set<String> studioNumNodeProperties = <String>{'value', 'height'};

/// Claves de token que el inspector puede editar (deny-by-default).
final Set<String> studioEditableTokenKeys = <String>{
  ...colorKeys,
  ...minValues.keys,
};

/// Valor tipado de una propiedad editable del nodo, o `null` si no existe o no
/// es editable. El inspector genera sus campos a partir de esta misma lista.
Object? studioNodePropertyValue(DesignNode node, String property) {
  if (!studioEditableNodeProperties.contains(property)) return null;
  return switch (property) {
    'key' => node.key,
    'titleKey' => node.titleKey,
    'when' => node.when,
    'value' => node.value,
    'height' => node.height,
    'alignment' => node.alignment,
    _ => null,
  };
}

/// Texto inicial de un campo de propiedad del nodo.
String? studioNodePropertyText(DesignNode node, String property) =>
    studioNodePropertyValue(node, property)?.toString();

/// Error en vivo de un campo numérico del inspector. Las reglas de `height`
/// reutilizan `minTouchTarget`; el controller aplica el mismo mínimo.
String? studioNodePropertyError(String property, String text) {
  if (!studioNumNodeProperties.contains(property)) return null;
  if (text.trim().isEmpty) return null;
  final num? value = num.tryParse(text.trim());
  if (value == null || !value.isFinite) return 'Debe ser un número';
  if (property == 'height' && value < minTouchTarget) {
    return 'La altura mínima es 48 dp';
  }
  return null;
}

/// Carga el documento inicial desde [path].
DesignSeed loadStudioDocument([String path = studioDefaultDesignPath]) {
  final File file = File(path);
  if (!file.existsSync()) {
    throw StateError('No existe el documento de diseño: $path');
  }
  return DesignSeed.fromJson(jsonDecode(file.readAsStringSync()));
}

/// Resuelve un nodo por su ruta en el árbol: índices en `children`
/// (`'0.2'` = hijo 2 del nodo 0) y el token `c` para el `child` único
/// (`'0.c'` = child del nodo 0). Devuelve `null` si la ruta no existe.
DesignNode? studioNodeAtPath(List<DesignNode> roots, String path) {
  if (path.isEmpty) return null;
  final List<String> tokens = path.split('.');
  DesignNode? current;
  List<DesignNode>? level = roots;
  for (final String token in tokens) {
    DesignNode? next;
    if (token == 'c') {
      next = current?.child;
    } else {
      final int index = int.tryParse(token) ?? -1;
      if (level == null || index < 0 || index >= level.length) return null;
      next = level[index];
    }
    if (next == null) return null;
    current = next;
    level = next.children;
  }
  return current;
}

/// Estado completo de una sesión de edición, capturado antes de cada mutación
/// real (T26). La geometría y los flags se copian en profundidad porque sus
/// mapas/sets son mutables. Del documento se copian las listas de nodos:
/// `addNode` y `moveLayer` escriben in situ en esas listas, así que guardar
/// solo la referencia perdería el estado previo. El resto de campos del seed
/// se sustituye por valores nuevos en cada mutación y se guarda por referencia.
/// Las preferencias de herramienta quedan fuera: cambiar el snapping no es una
/// edición del documento.
class _StudioSnapshot {
  const _StudioSnapshot({
    required this.document,
    required this.screen,
    required this.breakpoint,
    required this.selectedNodePath,
    required this.selectedSkinId,
    required this.selectedProfileId,
    required this.geometry,
    required this.hidden,
    required this.locked,
  });

  final DesignSeed document;
  final String screen;
  final String breakpoint;
  final String selectedNodePath;
  final String? selectedSkinId;
  final String? selectedProfileId;
  final Map<String, Map<String, Map<String, StudioGeometry>>> geometry;
  final Map<String, Map<String, Set<String>>> hidden;
  final Map<String, Map<String, Set<String>>> locked;
}

Map<String, Map<String, Map<String, StudioGeometry>>> _copyGeometry(
  Map<String, Map<String, Map<String, StudioGeometry>>> source,
) => source.map(
  (String screen, Map<String, Map<String, StudioGeometry>> breakpoints) =>
      MapEntry<String, Map<String, Map<String, StudioGeometry>>>(
        screen,
        breakpoints.map(
          (String breakpoint, Map<String, StudioGeometry> paths) =>
              MapEntry<String, Map<String, StudioGeometry>>(
                breakpoint,
                Map<String, StudioGeometry>.from(paths),
              ),
        ),
      ),
);

/// Copia del documento con las listas de nodos aisladas. Solo esas listas
/// (y los `children`/`child` de cada nodo) se mutan in situ en el Studio.
DesignSeed _copyDocument(DesignSeed document) => DesignSeed(
  schemaVersion: document.schemaVersion,
  version: document.version,
  channels: document.channels,
  skins: document.skins,
  images: document.images,
  screens: document.screens.map(
    (String screen, Map<String, List<DesignNode>> breakpoints) =>
        MapEntry<String, Map<String, List<DesignNode>>>(
          screen,
          breakpoints.map(
            (String breakpoint, List<DesignNode> nodes) =>
                MapEntry<String, List<DesignNode>>(
                  breakpoint,
                  _copyNodeList(nodes),
                ),
          ),
        ),
  ),
  profiles: document.profiles,
  dimensions: document.dimensions,
  sounds: document.sounds,
  monetization: document.monetization,
  publishing: document.publishing,
);

List<DesignNode> _copyNodeList(List<DesignNode> nodes) => <DesignNode>[
  for (final DesignNode node in nodes) _copyNodeTree(node),
];

DesignNode _copyNodeTree(DesignNode node) => DesignNode(
  type: node.type,
  key: node.key,
  titleKey: node.titleKey,
  when: node.when,
  value: node.value,
  height: node.height,
  alignment: node.alignment,
  child: node.child == null ? null : _copyNodeTree(node.child!),
  children: node.children == null ? null : _copyNodeList(node.children!),
);

Map<String, Map<String, Set<String>>> _copyFlags(
  Map<String, Map<String, Set<String>>> source,
) => source.map(
  (String screen, Map<String, Set<String>> breakpoints) =>
      MapEntry<String, Map<String, Set<String>>>(
        screen,
        breakpoints.map(
          (String breakpoint, Set<String> paths) =>
              MapEntry<String, Set<String>>(
                breakpoint,
                Set<String>.from(paths),
              ),
        ),
      ),
);

/// Gate de aplicación inyectable (T27): los tests de UI observan el flag
/// `write` sin tocar disco. Por defecto se serializa, valida y compila en la
/// raíz de trabajo real.
typedef StudioApplyCallback =
    StudioApplyResult Function(DesignSeed document, {required bool write});

/// Guardar persiste el documento sin validarlo ni compilarlo (T28).
typedef StudioSaveCallback = StudioSaveResult Function(DesignSeed document);

/// Recargar sustituye el documento abierto por lo que hay en disco (T28).
typedef StudioReloadCallback = DesignSeed Function();

/// Callback real contra disco, ligado a la ruta del documento abierto.
StudioApplyCallback _diskApplyCallback(String designPath) =>
    (DesignSeed document, {required bool write}) => applyStudioDocument(
      document,
      projectRoot: Directory.current,
      designPath: designPath,
      write: write,
    );

StudioSaveCallback _diskSaveCallback(String designPath) =>
    (DesignSeed document) => saveStudioDocument(
      document,
      projectRoot: Directory.current,
      designPath: designPath,
    );

StudioReloadCallback _diskReloadCallback(String designPath) =>
    () => loadStudioDocumentFromDisk(
      projectRoot: Directory.current,
      designPath: designPath,
    );

class StudioController extends ChangeNotifier {
  StudioController({
    required DesignSeed document,
    String? screen,
    String? breakpoint,
    String designPath = studioDefaultDesignPath,
    StudioApplyCallback? applyCallback,
    StudioSaveCallback? saveCallback,
    StudioReloadCallback? reloadCallback,
  }) : _document = document,
       _designPath = designPath,
       _screen = screen != null && document.screens.containsKey(screen)
           ? screen
           : _firstScreen(document),
       _breakpoint =
           breakpoint != null && designBreakpoints.contains(breakpoint)
           ? breakpoint
           : designBreakpoints.first,
       _selectedSkinId = document.skins.isEmpty
           ? null
           : document.skins.first.id,
       _selectedProfileId = document.profiles.isEmpty
           ? null
           : document.profiles.first.id,
       _applyCallback = applyCallback ?? _diskApplyCallback(designPath),
       _saveCallback = saveCallback ?? _diskSaveCallback(designPath),
       _reloadCallback = reloadCallback ?? _diskReloadCallback(designPath);

  DesignSeed _document;

  /// Ruta del documento que usa el callback por defecto.
  final String _designPath;

  /// Único punto de aplicación; inyectable para probar la UI sin disco.
  final StudioApplyCallback _applyCallback;

  /// Puntos de persistencia; inyectables para probar la UI sin disco.
  final StudioSaveCallback _saveCallback;
  final StudioReloadCallback _reloadCallback;

  /// Último guardado y su mensaje legible; `null` antes de la primera acción.
  StudioSaveResult? _lastSaveResult;
  String? _persistenceStatus;

  String _screen;
  String _breakpoint;
  String _selectedNodePath = '';
  String? _selectedSkinId;
  String? _selectedProfileId;

  // Geometría del editor, separada del documento: pantalla → breakpoint →
  // ruta del nodo → rectángulo. Cambiar de breakpoint conserva la posición.
  final Map<String, Map<String, Map<String, StudioGeometry>>> _geometry =
      <String, Map<String, Map<String, StudioGeometry>>>{};

  // T24 — estado de edición de capas, también separado del documento (ADR-0015):
  // pantalla → breakpoint → conjunto de rutas. Solo las rutas presentes son
  // `true`; ausencia = valor por defecto (`false`).
  final Map<String, Map<String, Set<String>>> _hidden =
      <String, Map<String, Set<String>>>{};
  final Map<String, Map<String, Set<String>>> _locked =
      <String, Map<String, Set<String>>>{};
  bool _snappingEnabled = false;
  double _snapGrid = studioDefaultSnapGrid;

  // T26 — historial de la herramienta. Solo entra aquí el estado anterior a
  // una mutación real; nunca se serializa en el spec ni en `serializeLayout`.
  static const int historyLimit = 50;
  final List<_StudioSnapshot> _undoStack = <_StudioSnapshot>[];
  final List<_StudioSnapshot> _redoStack = <_StudioSnapshot>[];

  // Agrupación determinista de gestos: `beginInteraction` guarda el estado
  // inicial; la primera mutación real lo consume y las siguientes del mismo
  // gesto no empujan nada. Sin temporizadores ni reloj.
  String? _interactionKey;
  _StudioSnapshot? _pendingInteractionSnapshot;

  static String _firstScreen(DesignSeed document) =>
      document.screens.isEmpty ? '' : document.screens.keys.first;

  DesignSeed get document => _document;

  /// Ruta del documento abierto, usada por el callback real de aplicación.
  String get designPath => _designPath;

  /// Resultado del último Guardar; no forma parte del documento ni del undo.
  StudioSaveResult? get lastSaveResult => _lastSaveResult;

  /// Último mensaje de Guardar/Recargar, listo para mostrar en la herramienta.
  String? get persistenceStatus => _persistenceStatus;

  /// Pantallas del documento, en orden del JSON.
  List<String> get screens => _document.screens.keys.toList();

  String get screen => _screen;

  /// Breakpoints soportados por el esquema (`mobile`, `tablet`, `desktop`).
  List<String> get breakpoints => designBreakpoints.toList();

  String get breakpoint => _breakpoint;

  /// Tipos de la paleta, en el orden de `designNodeTypes`.
  List<String> get paletteTypes => designNodeTypes.toList();

  /// Nodos del documento para la pantalla y el breakpoint seleccionados.
  List<DesignNode> get currentNodes =>
      _document.screens[_screen]?[_breakpoint] ?? const <DesignNode>[];

  /// Los mismos nodos en la forma JSON que consume `SpecRenderer`.
  List<Object?> get currentSpec => <Object?>[
    for (final DesignNode node in currentNodes) designNodeToJson(node),
  ];

  /// Ruta del nodo seleccionado en las capas; vacío = nada seleccionado.
  String get selectedNodePath => _selectedNodePath;

  DesignNode? get selectedNode =>
      studioNodeAtPath(currentNodes, _selectedNodePath);

  /// Rectángulo del nodo seleccionado, o `null` si no hay selección.
  StudioGeometry? get selectedGeometry =>
      _selectedNodePath.isEmpty ? null : geometryOf(_selectedNodePath);

  /// El snapping es una ayuda opcional del editor: desactivado conserva la
  /// precisión de coma flotante de las coordenadas introducidas.
  bool get snappingEnabled => _snappingEnabled;

  double get snapGrid => _snapGrid;

  void setSnapping(bool enabled) {
    if (enabled == _snappingEnabled) return;
    _snappingEnabled = enabled;
    notifyListeners();
  }

  void setSnapGrid(double value) {
    final double grid = value.isFinite && value >= 1
        ? value
        : studioDefaultSnapGrid;
    if (grid == _snapGrid) return;
    _snapGrid = grid;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // T26 — undo/redo e interacciones agrupadas
  // ---------------------------------------------------------------------------

  bool get canUndo => _undoStack.isNotEmpty;

  bool get canRedo => _redoStack.isNotEmpty;

  /// Empieza un gesto con clave [key] (por ejemplo `move:0`). Captura el
  /// estado previo una sola vez; la primera mutación real del gesto lo empuja.
  /// Un `beginInteraction` anidado se ignora para no perder la captura original.
  void beginInteraction(String key) {
    if (_interactionKey != null) return;
    _interactionKey = key;
    _pendingInteractionSnapshot = _captureSnapshot();
  }

  /// Termina el gesto. Si no hubo mutaciones, la captura se descarta.
  void endInteraction() => _cancelInteraction();

  /// Cancela la captura pendiente sin notificar. La navegación y las operaciones
  /// que restauran estado la usan para no empujar un snapshot obsoleto.
  void _cancelInteraction() {
    _interactionKey = null;
    _pendingInteractionSnapshot = null;
  }

  /// Restaura el estado anterior. Con pila vacía no notifica; cancela siempre
  /// cualquier interacción pendiente para no restaurar un estado obsoleto.
  void undo() {
    _cancelInteraction();
    if (!canUndo) return;
    final _StudioSnapshot current = _captureSnapshot();
    final _StudioSnapshot previous = _undoStack.removeLast();
    _redoStack.add(current);
    _restoreSnapshot(previous);
    notifyListeners();
  }

  /// Restaura el estado siguiente. Con pila vacía no notifica.
  void redo() {
    _cancelInteraction();
    if (!canRedo) return;
    final _StudioSnapshot next = _redoStack.removeLast();
    _pushUndo(_captureSnapshot());
    _restoreSnapshot(next);
    notifyListeners();
  }

  /// Empuja el estado previo de una mutación real y descarta el redo.
  /// Se llama justo antes de cambiar algo, nunca en no-ops ni validaciones.
  void _recordMutation() {
    final _StudioSnapshot? pending = _pendingInteractionSnapshot;
    if (pending != null) {
      // Primera mutación del gesto: se empuja la captura del inicio.
      _pendingInteractionSnapshot = null;
      _pushUndo(pending);
    } else if (_interactionKey == null) {
      // Sin gesto activo: cada mutación es una entrada independiente.
      _pushUndo(_captureSnapshot());
    }
    _redoStack.clear();
  }

  void _pushUndo(_StudioSnapshot snapshot) {
    _undoStack.add(snapshot);
    if (_undoStack.length > historyLimit) {
      _undoStack.removeAt(0);
    }
  }

  _StudioSnapshot _captureSnapshot() => _StudioSnapshot(
    document: _copyDocument(_document),
    screen: _screen,
    breakpoint: _breakpoint,
    selectedNodePath: _selectedNodePath,
    selectedSkinId: _selectedSkinId,
    selectedProfileId: _selectedProfileId,
    geometry: _copyGeometry(_geometry),
    hidden: _copyFlags(_hidden),
    locked: _copyFlags(_locked),
  );

  void _restoreSnapshot(_StudioSnapshot snapshot) {
    _document = snapshot.document;
    _screen = snapshot.screen;
    _breakpoint = snapshot.breakpoint;
    _selectedNodePath = snapshot.selectedNodePath;
    _selectedSkinId = snapshot.selectedSkinId;
    _selectedProfileId = snapshot.selectedProfileId;
    _geometry
      ..clear()
      ..addAll(_copyGeometry(snapshot.geometry));
    _hidden
      ..clear()
      ..addAll(_copyFlags(snapshot.hidden));
    _locked
      ..clear()
      ..addAll(_copyFlags(snapshot.locked));
  }

  /// Frame del breakpoint activo, según las dimensiones del documento.
  Size get frame => studioFrameSize(_document, _breakpoint);

  /// Rectángulo de un nodo del breakpoint activo. Los nodos que vienen del
  /// documento (no creados con la paleta) reciben una geometría inicial
  /// determinista sin mutar el `DesignNode`.
  StudioGeometry? geometryOf(String path) {
    if (path.isEmpty || studioNodeAtPath(currentNodes, path) == null) {
      return null;
    }
    final StudioGeometry? stored = _geometryMap()[path];
    return stored ?? _clampGeometry(_defaultGeometry(path), frame);
  }

  void selectScreen(String value) {
    if (value == _screen || !_document.screens.containsKey(value)) return;
    _cancelInteraction();
    _screen = value;
    _selectedNodePath = '';
    notifyListeners();
  }

  void selectBreakpoint(String value) {
    if (value == _breakpoint || !designBreakpoints.contains(value)) return;
    _cancelInteraction();
    _breakpoint = value;
    _selectedNodePath = '';
    notifyListeners();
  }

  /// Añade un nodo de [type] al final del breakpoint actual, lo selecciona
  /// (para que aparezca en capas e inspector) y devuelve su ruta.
  ///
  /// Deny-by-default: si [type] no pertenece a `designNodeTypes` o la
  /// pantalla/breakpoint actual no existe en el documento, no se muta nada y
  /// se devuelve `null`.
  String? addNode(String type) {
    if (!designNodeTypes.contains(type)) return null;
    final Map<String, List<DesignNode>>? breakpoints =
        _document.screens[_screen];
    if (breakpoints == null) return null;
    _recordMutation();
    final List<DesignNode> nodes = breakpoints[_breakpoint] ??= <DesignNode>[];
    final String path = '${nodes.length}';
    nodes.add(DesignNode(type: type));
    // El nodo nuevo entra ya dentro del frame del breakpoint.
    _geometryMap()[path] = _clampGeometry(_defaultGeometry(path), frame);
    _selectedNodePath = path;
    notifyListeners();
    return path;
  }

  void selectNode(String path) {
    if (path == _selectedNodePath) return;
    if (studioNodeAtPath(currentNodes, path) == null) return;
    _cancelInteraction();
    _selectedNodePath = path;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedNodePath.isEmpty) return;
    _cancelInteraction();
    _selectedNodePath = '';
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // T24 — capas: visibilidad, bloqueo y reordenación
  // ---------------------------------------------------------------------------

  /// Visibilidad de edición de un nodo. `false` por defecto, también en rutas
  /// inválidas: ocultar nunca elimina el nodo del spec (ADR-0015).
  bool isNodeHidden(String path) => _hiddenSet().contains(path);

  /// Bloqueo propio de un nodo, sin contar el de sus ancestros.
  bool isNodeLocked(String path) => _lockedSet().contains(path);

  void setNodeHidden(String path, bool value) {
    if (studioNodeAtPath(currentNodes, path) == null) return;
    if (isNodeEffectivelyLocked(path)) return;
    final Set<String> hidden = _hiddenSet();
    if (value == hidden.contains(path)) return;
    _recordMutation();
    if (value) {
      hidden.add(path);
    } else {
      hidden.remove(path);
    }
    notifyListeners();
  }

  void setNodeLocked(String path, bool value) {
    if (studioNodeAtPath(currentNodes, path) == null) return;
    final Set<String> locked = _lockedSet();
    if (value == locked.contains(path)) return;
    _recordMutation();
    if (value) {
      locked.add(path);
    } else {
      locked.remove(path);
    }
    notifyListeners();
  }

  /// `true` si el nodo o cualquiera de sus ancestros está bloqueado.
  bool isNodeEffectivelyLocked(String path) {
    if (path.isEmpty) return false;
    if (isNodeLocked(path)) return true;
    final List<String> tokens = path.split('.');
    String prefix = '';
    for (int i = 0; i < tokens.length - 1; i++) {
      prefix = prefix.isEmpty ? tokens[i] : '$prefix.${tokens[i]}';
      if (isNodeLocked(prefix)) return true;
    }
    return false;
  }

  /// ¿Se puede intercambiar el nodo con el hermano anterior (`up`) o siguiente?
  bool canMoveLayer(String path, {required bool up}) {
    if (studioNodeAtPath(currentNodes, path) == null) return false;
    if (isNodeEffectivelyLocked(path)) return false;
    final List<DesignNode>? siblings = _siblingList(path);
    if (siblings == null) return false;
    final int index = int.tryParse(_splitPath(path)!.token) ?? -1;
    if (index < 0) return false;
    return up ? index > 0 : index < siblings.length - 1;
  }

  /// Reordena el nodo dentro de su lista (raíz o `children`). El `child`
  /// único no tiene hermanos. Mueve también geometría, flags y selección para
  /// que sigan apuntando al mismo nodo después del cambio de ruta.
  void moveLayer(String path, {required bool up}) {
    if (!canMoveLayer(path, up: up)) return;
    _recordMutation();
    final List<DesignNode> siblings = _siblingList(path)!;
    final int index = int.tryParse(_splitPath(path)!.token)!;
    final int target = index + (up ? -1 : 1);
    final String otherPath = _replaceLastToken(path, '$target');

    // Materializa la geometría derivada de la ruta antes de mover: así un
    // nodo sin rectángulo guardado no cambia de posición al reordenarse.
    for (final String candidate in _allNodePaths()) {
      if (_isUnder(candidate, path) || _isUnder(candidate, otherPath)) {
        _geometryMap()[candidate] = geometryOf(candidate)!;
      }
    }

    final DesignNode node = siblings[index];
    siblings[index] = siblings[target];
    siblings[target] = node;

    // Tras el intercambio, cada nodo toma la ruta que ocupaba el otro.
    final String newPath = otherPath;
    final String otherNewPath = path;
    _remapLayerState((String candidate) {
      if (_isUnder(candidate, path)) {
        return newPath + candidate.substring(path.length);
      }
      if (_isUnder(candidate, otherPath)) {
        return otherNewPath + candidate.substring(otherPath.length);
      }
      return candidate;
    });
    notifyListeners();
  }

  void _remapLayerState(String Function(String path) remap) {
    final Map<String, StudioGeometry> geometry = _geometryMap();
    final Map<String, StudioGeometry> remappedGeometry =
        <String, StudioGeometry>{
          for (final MapEntry<String, StudioGeometry> entry in geometry.entries)
            remap(entry.key): entry.value,
        };
    geometry
      ..clear()
      ..addAll(remappedGeometry);

    final Set<String> hidden = _hiddenSet();
    final Set<String> remappedHidden = hidden.map(remap).toSet();
    hidden
      ..clear()
      ..addAll(remappedHidden);

    final Set<String> locked = _lockedSet();
    final Set<String> remappedLocked = locked.map(remap).toSet();
    locked
      ..clear()
      ..addAll(remappedLocked);

    if (_selectedNodePath.isNotEmpty) {
      _selectedNodePath = remap(_selectedNodePath);
    }
  }

  ({String parent, String token})? _splitPath(String path) {
    if (path.isEmpty) return null;
    final int dot = path.lastIndexOf('.');
    if (dot < 0) return (parent: '', token: path);
    return (parent: path.substring(0, dot), token: path.substring(dot + 1));
  }

  String _replaceLastToken(String path, String token) {
    final String parent = _splitPath(path)!.parent;
    return parent.isEmpty ? token : '$parent.$token';
  }

  bool _isUnder(String candidate, String root) =>
      candidate == root || candidate.startsWith('$root.');

  /// Lista mutable de hermanos de [path] (raíz o `children` del padre).
  /// Devuelve `null` para el token `c` y para rutas sin lista asociada.
  List<DesignNode>? _siblingList(String path) {
    final ({String parent, String token})? split = _splitPath(path);
    if (split == null || split.token == 'c') return null;
    final int index = int.tryParse(split.token) ?? -1;
    if (index < 0) return null;
    List<DesignNode>? siblings;
    if (split.parent.isEmpty) {
      siblings = _document.screens[_screen]?[_breakpoint];
    } else {
      final DesignNode? parent = studioNodeAtPath(currentNodes, split.parent);
      siblings = parent?.children;
    }
    if (siblings == null || index >= siblings.length) return null;
    return siblings;
  }

  /// Todas las rutas válidas del breakpoint activo, incluidos `child` y
  /// `children` en cualquier profundidad.
  List<String> _allNodePaths() {
    final List<String> paths = <String>[];
    void walk(
      List<DesignNode> nodes,
      String basePath, {
      bool singleChild = false,
    }) {
      for (int i = 0; i < nodes.length; i++) {
        final String path = singleChild
            ? '$basePath.c'
            : basePath.isEmpty
            ? '$i'
            : '$basePath.$i';
        paths.add(path);
        final DesignNode node = nodes[i];
        if (node.child != null) {
          walk(<DesignNode>[node.child!], path, singleChild: true);
        }
        final List<DesignNode>? children = node.children;
        if (children != null) walk(children, path);
      }
    }

    walk(currentNodes, '');
    return paths;
  }

  // ---------------------------------------------------------------------------
  // T25 — inspector: tokens de skin, propiedades del nodo y fórmulas
  //
  // Tokens, propiedades y fórmulas SÍ son documento (ADR-0015): se reescribe
  // el `DesignSeed` inmutable. Geometría, hidden y locked siguen fuera de él.
  // ---------------------------------------------------------------------------

  String? get selectedSkinId => _selectedSkinId;

  void selectSkin(String id) {
    if (id == _selectedSkinId || _skin(id) == null) return;
    _cancelInteraction();
    _selectedSkinId = id;
    notifyListeners();
  }

  /// Copia de los tokens de [id]; `{}` si la skin no existe. La copia evita
  /// escribir en el documento sin pasar por [setSkinToken].
  Map<String, Object?> skinTokens(String id) {
    final SkinSpec? skin = _skin(id);
    return skin == null
        ? const <String, Object?>{}
        : Map<String, Object?>.from(skin.tokens);
  }

  /// Escribe un token conocido de una skin conocida. Los valores numéricos que
  /// llegan como texto de un `TextField` se normalizan; los inválidos se
  /// conservan para que `validateTokens` pueda mostrar el error en vivo.
  void setSkinToken(String id, String key, Object? value) {
    final int index = _document.skins.indexWhere(
      (SkinSpec skin) => skin.id == id,
    );
    if (index < 0 || !studioEditableTokenKeys.contains(key)) return;
    final SkinSpec skin = _document.skins[index];

    Object? normalized = value;
    if (value is String && minValues.containsKey(key)) {
      final num? parsed = num.tryParse(value.trim().replaceFirst(',', '.'));
      if (parsed != null && parsed.isFinite) normalized = parsed;
    }
    if (skin.tokens[key] == normalized) return;
    _recordMutation();

    final Map<String, Object?> tokens = Map<String, Object?>.from(skin.tokens);
    if (normalized == null) {
      tokens.remove(key);
    } else {
      tokens[key] = normalized;
    }
    final List<SkinSpec> skins = List<SkinSpec>.from(_document.skins);
    skins[index] = SkinSpec(
      id: skin.id,
      nameKey: skin.nameKey,
      isDefault: skin.isDefault,
      tokens: tokens,
      images: skin.images,
    );
    _document = _documentWith(skins: skins);
    notifyListeners();
  }

  /// Reglas reales de `token_validation.dart`, sin duplicarlas aquí.
  List<String> validateSkinTokens(String id) {
    final SkinSpec? skin = _skin(id);
    if (skin == null) return <String>['skin desconocida: $id'];
    return validateTokens(skin.tokens);
  }

  /// Escribe una propiedad editable del nodo seleccionado por [path].
  ///
  /// Deny-by-default: solo las seis propiedades de
  /// [studioEditableNodeProperties], tipos correctos, `height >= 48` y nodos
  /// no bloqueados (incluidos sus ancestros). `null` borra la opcional.
  void setNodeProperty(String path, String property, Object? value) {
    if (!studioEditableNodeProperties.contains(property)) return;
    final DesignNode? node = studioNodeAtPath(currentNodes, path);
    if (node == null || isNodeEffectivelyLocked(path)) return;

    Object? normalized;
    if (value == null) {
      normalized = null;
    } else if (studioStringNodeProperties.contains(property)) {
      if (value is! String) return;
      normalized = value;
    } else if (studioNumNodeProperties.contains(property)) {
      if (value is num) {
        if (!value.isFinite) return;
        normalized = value;
      } else if (value is String) {
        final num? parsed = num.tryParse(value.trim());
        if (parsed == null || !parsed.isFinite) return;
        normalized = parsed;
      } else {
        return;
      }
      if (property == 'height' && (normalized as num) < minTouchTarget) {
        return;
      }
    } else {
      return;
    }
    if (studioNodePropertyValue(node, property) == normalized) return;
    _recordMutation();

    final Map<String, Map<String, List<DesignNode>>> screens =
        Map<String, Map<String, List<DesignNode>>>.from(_document.screens);
    final Map<String, List<DesignNode>> breakpoints =
        Map<String, List<DesignNode>>.from(screens[_screen]!);
    breakpoints[_breakpoint] = _replaceNodeAtPath(
      breakpoints[_breakpoint]!,
      path.split('.'),
      _nodeWithProperty(node, property, normalized),
    );
    screens[_screen] = breakpoints;
    _document = _documentWith(screens: screens);
    notifyListeners();
  }

  String? get selectedProfileId => _selectedProfileId;

  void selectProfile(String id) {
    if (id == _selectedProfileId || _profile(id) == null) return;
    _cancelInteraction();
    _selectedProfileId = id;
    notifyListeners();
  }

  /// Guarda la fórmula [name] del perfil [profileId] en el documento, aunque
  /// sea inválida: T27 es la barrera de compilación, no este editor.
  void setProfileFormula(String profileId, String name, String expression) {
    final int index = _document.profiles.indexWhere(
      (ProfileSpec profile) => profile.id == profileId,
    );
    if (index < 0) return;
    final ProfileSpec profile = _document.profiles[index];
    if (!profile.formulas.containsKey(name) ||
        profile.formulas[name] == expression) {
      return;
    }
    _recordMutation();
    final Map<String, String> formulas = Map<String, String>.from(
      profile.formulas,
    );
    formulas[name] = expression;
    final List<ProfileSpec> profiles = List<ProfileSpec>.from(
      _document.profiles,
    );
    profiles[index] = ProfileSpec(
      id: profile.id,
      labelKey: profile.labelKey,
      capabilityId: profile.capabilityId,
      isScientific: profile.isScientific,
      defaultAngleMode: profile.defaultAngleMode,
      decimalDigits: profile.decimalDigits,
      inputs: profile.inputs,
      formulas: formulas,
      keyRows: profile.keyRows,
    );
    _document = _documentWith(profiles: profiles);
    notifyListeners();
  }

  /// Validación en vivo: sintaxis, variables, funciones de la capability,
  /// recursión y presupuesto. Nunca ejecuta ni evalúa numéricamente.
  List<String> validateProfileFormula(
    String profileId,
    String name,
    String expression,
  ) {
    final ProfileSpec? profile = _profile(profileId);
    if (profile == null) return <String>['perfil desconocido: $profileId'];
    return validateStudioFormula(
      name: name,
      expression: expression,
      inputs: profile.inputs,
      capabilityId: profile.capabilityId,
      formulaNames: _document.profiles
          .expand((ProfileSpec p) => p.formulas.keys)
          .toSet(),
    );
  }

  /// Añade un perfil nuevo con valores por defecto (T53).
  void addProfile(String id) {
    if (id.trim().isEmpty) return;
    if (_document.profiles.any((ProfileSpec p) => p.id == id)) return;
    final List<ProfileSpec> profiles = List<ProfileSpec>.from(
      _document.profiles,
    );
    profiles.add(
      ProfileSpec(
        id: id,
        labelKey: id,
        capabilityId: 'basic',
        isScientific: false,
        defaultAngleMode: 'degrees',
        decimalDigits: 8,
        inputs: const <String>[],
        formulas: const <String, String>{},
        keyRows: const <List<String>>[],
      ),
    );
    _recordMutation();
    _document = _documentWith(profiles: profiles);
    selectProfile(id);
    notifyListeners();
  }

  /// Importa una imagen PNG desde [filePath]: valida existencia, tamaño,
  /// dimensiones y checksum, y la añade al documento. Devuelve null si tuvo
  /// éxito o un mensaje de error legible (T35/T36).
  String? importImage(
    String filePath, {
    int maxWidth = 2048,
    int maxHeight = 2048,
    int maxBytes = 1024 * 1024,
  }) {
    final File file = File(filePath);
    if (!file.existsSync()) {
      return 'archivo no existe: $filePath';
    }
    final List<int> bytes = file.readAsBytesSync();
    if (bytes.length > maxBytes) {
      return 'excede $maxBytes bytes';
    }
    final ({int width, int height})? size = _pngSize(bytes);
    if (size == null) {
      return 'no es un PNG válido';
    }
    if (size.width > maxWidth || size.height > maxHeight) {
      return 'dimensiones ${size.width}x${size.height} exceden '
          '$maxWidth x $maxHeight';
    }
    final String checksum = sha256.convert(bytes).toString();
    final String baseName = filePath.split(RegExp(r'[/\\]')).last;
    final String id = baseName
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    if (_document.images.any((ImageSpec image) => image.id == id)) {
      return 'id de imagen duplicado: $id';
    }
    final List<ImageSpec> images = List<ImageSpec>.from(_document.images);
    images.add(
      ImageSpec(
        id: id,
        file: baseName,
        format: 'png',
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        checksum: checksum,
      ),
    );
    _recordMutation();
    _document = _documentWith(images: images);
    notifyListeners();
    return null;
  }

  ({int width, int height})? _pngSize(List<int> bytes) {
    const List<int> signature = <int>[
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
    ];
    if (bytes.length < 24) return null;
    for (int i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return null;
    }
    if (bytes[12] != 0x49 ||
        bytes[13] != 0x48 ||
        bytes[14] != 0x44 ||
        bytes[15] != 0x52) {
      return null;
    }
    final int width =
        (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
    final int height =
        (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
    if (width <= 0 || height <= 0) return null;
    return (width: width, height: height);
  }

  /// Evalúa [expression] con los valores de ejemplo [values] (uno por input) y
  /// devuelve (value: resultado, error: null) si es finito, o (value: null,
  /// error: código) si falla. No muta el documento ni valida build-time (T32).
  ({double? value, String? error}) testProfileFormula(
    String profileId,
    String name,
    String expression,
    Map<String, num> values,
  ) {
    final ProfileSpec? profile = _profile(profileId);
    if (profile == null) {
      return (value: null, error: 'perfil desconocido: $profileId');
    }
    final CalculatorCapability capability = profile.capabilityId == 'scientific'
        ? const ScientificCapability()
        : const BasicCapability();
    final AngleMode angleMode = profile.defaultAngleMode == 'radians'
        ? AngleMode.radians
        : AngleMode.degrees;

    // Normalizar variables como el motor (rechaza colisiones de caso).
    final Map<String, num> normalized = <String, num>{};
    for (final MapEntry<String, num> entry in values.entries) {
      final String key = entry.key.toLowerCase();
      if (normalized.containsKey(key)) {
        return (value: null, error: 'duplicateVariable');
      }
      normalized[key] = entry.value;
    }

    try {
      final List<Token> tokens = const Lexer().tokenize(expression);
      final ExprNode tree = Parser(tokens, variables: normalized).parse();
      final double result = Evaluator(
        capability,
        angleMode,
        variables: normalized,
      ).evaluate(tree);
      if (!result.isFinite) {
        return (value: null, error: 'nonFiniteResult');
      }
      return (value: result, error: null);
    } on CalculatorException catch (error) {
      return (value: null, error: error.message);
    }
  }

  SkinSpec? _skin(String id) {
    for (final SkinSpec skin in _document.skins) {
      if (skin.id == id) return skin;
    }
    return null;
  }

  ProfileSpec? _profile(String id) {
    for (final ProfileSpec profile in _document.profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  DesignSeed _documentWith({
    List<SkinSpec>? skins,
    List<ProfileSpec>? profiles,
    List<ImageSpec>? images,
    Map<String, Map<String, List<DesignNode>>>? screens,
  }) {
    return DesignSeed(
      schemaVersion: _document.schemaVersion,
      version: _document.version,
      channels: _document.channels,
      skins: skins ?? _document.skins,
      images: images ?? _document.images,
      screens: screens ?? _document.screens,
      profiles: profiles ?? _document.profiles,
      dimensions: _document.dimensions,
      sounds: _document.sounds,
      monetization: _document.monetization,
      publishing: _document.publishing,
    );
  }

  DesignNode _nodeWithProperty(
    DesignNode node,
    String property,
    Object? value,
  ) {
    return DesignNode(
      type: node.type,
      key: property == 'key' ? value as String? : node.key,
      titleKey: property == 'titleKey' ? value as String? : node.titleKey,
      when: property == 'when' ? value as String? : node.when,
      value: property == 'value' ? value as num? : node.value,
      height: property == 'height' ? value as num? : node.height,
      alignment: property == 'alignment' ? value as String? : node.alignment,
      child: node.child,
      children: node.children,
    );
  }

  /// Reconstruye el camino hasta [path] (índices o `c`) devolviendo nuevos
  /// nodos y listas; el documento original nunca se muta.
  List<DesignNode> _replaceNodeAtPath(
    List<DesignNode> nodes,
    List<String> tokens,
    DesignNode updated,
  ) {
    if (tokens.isEmpty) return nodes;
    final int index = int.tryParse(tokens.first) ?? -1;
    if (index < 0 || index >= nodes.length) return nodes;
    final List<DesignNode> copy = List<DesignNode>.from(nodes);
    copy[index] = tokens.length == 1
        ? updated
        : _replaceNodeIn(copy[index], tokens.sublist(1), updated);
    return copy;
  }

  DesignNode _replaceNodeIn(
    DesignNode node,
    List<String> tokens,
    DesignNode updated,
  ) {
    if (tokens.isEmpty) return updated;
    final String token = tokens.first;
    if (token == 'c') {
      final DesignNode? child = node.child;
      if (child == null) return node;
      return _copyNode(
        node,
        child: tokens.length == 1
            ? updated
            : _replaceNodeIn(child, tokens.sublist(1), updated),
      );
    }
    final int index = int.tryParse(token) ?? -1;
    final List<DesignNode>? children = node.children;
    if (children == null || index < 0 || index >= children.length) {
      return node;
    }
    return _copyNode(
      node,
      children: _replaceNodeAtPath(children, tokens, updated),
    );
  }

  DesignNode _copyNode(
    DesignNode node, {
    DesignNode? child,
    List<DesignNode>? children,
  }) {
    return DesignNode(
      type: node.type,
      key: node.key,
      titleKey: node.titleKey,
      when: node.when,
      value: node.value,
      height: node.height,
      alignment: node.alignment,
      child: child ?? node.child,
      children: children ?? node.children,
    );
  }

  // ---------------------------------------------------------------------------
  // T23 — mover, redimensionar y serializar geometría
  // ---------------------------------------------------------------------------

  /// Sustituye el rectángulo de un nodo, siempre dentro del frame y con
  /// `width`/`height` >= 48 dp. Es el único punto de escritura de geometría:
  /// mover y redimensionar pasan por aquí, igual que la serialización.
  void setNodeGeometry(String path, StudioGeometry geometry) {
    if (studioNodeAtPath(currentNodes, path) == null) return;
    if (isNodeEffectivelyLocked(path)) return;
    final StudioGeometry clamped = _clampGeometry(geometry, frame);
    if (clamped == geometryOf(path)) return;
    _recordMutation();
    _geometryMap()[path] = clamped;
    notifyListeners();
  }

  /// Coloca un nodo en una posición absoluta del frame (con snapping opcional).
  void setNodePosition(String path, {required double x, required double y}) {
    if (isNodeEffectivelyLocked(path)) return;
    final StudioGeometry? geometry = geometryOf(path);
    if (geometry == null) return;
    setNodeGeometry(path, geometry.copyWith(x: _snap(x), y: _snap(y)));
  }

  /// Mueve un nodo por el delta del gesto; actualiza sus coordenadas x/y.
  void moveNode(String path, {required double dx, required double dy}) {
    if (isNodeEffectivelyLocked(path)) return;
    final StudioGeometry? geometry = geometryOf(path);
    if (geometry == null) return;
    setNodePosition(path, x: geometry.x + dx, y: geometry.y + dy);
  }

  /// Redimensiona un nodo desde una de sus ocho manillas.
  ///
  /// El borde opuesto queda fijo, se aplica el mínimo de 48 dp al borde que se
  /// mueve (invariante de `keyMinHeight`) y el resultado se acota al frame.
  void resizeNode(
    String path,
    StudioResizeHandle handle, {
    double dx = 0,
    double dy = 0,
  }) {
    if (isNodeEffectivelyLocked(path)) return;
    final StudioGeometry? geometry = geometryOf(path);
    if (geometry == null) return;

    final bool moveLeft =
        handle == StudioResizeHandle.topLeft ||
        handle == StudioResizeHandle.left ||
        handle == StudioResizeHandle.bottomLeft;
    final bool moveRight =
        handle == StudioResizeHandle.topRight ||
        handle == StudioResizeHandle.right ||
        handle == StudioResizeHandle.bottomRight;
    final bool moveTop =
        handle == StudioResizeHandle.topLeft ||
        handle == StudioResizeHandle.top ||
        handle == StudioResizeHandle.topRight;
    final bool moveBottom =
        handle == StudioResizeHandle.bottomLeft ||
        handle == StudioResizeHandle.bottom ||
        handle == StudioResizeHandle.bottomRight;

    double left = geometry.x;
    double top = geometry.y;
    double right = geometry.x + geometry.width;
    double bottom = geometry.y + geometry.height;
    if (moveLeft) left = _snap(left + dx);
    if (moveRight) right = _snap(right + dx);
    if (moveTop) top = _snap(top + dy);
    if (moveBottom) bottom = _snap(bottom + dy);

    if (right - left < studioMinNodeWidth) {
      if (moveLeft && !moveRight) {
        left = right - studioMinNodeWidth;
      } else if (moveRight && !moveLeft) {
        right = left + studioMinNodeWidth;
      } else {
        left = 0;
        right = studioMinNodeWidth;
      }
    }
    if (bottom - top < studioMinNodeHeight) {
      if (moveTop && !moveBottom) {
        top = bottom - studioMinNodeHeight;
      } else if (moveBottom && !moveTop) {
        bottom = top + studioMinNodeHeight;
      } else {
        top = 0;
        bottom = studioMinNodeHeight;
      }
    }

    setNodeGeometry(
      path,
      StudioGeometry(
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
      ),
    );
  }

  /// Copia serializable de la geometría del breakpoint activo. Se emite por
  /// separado del spec: la app y el compilador siguen consumiendo solo datos
  /// de `designNodeToJson`, sin posiciones ni tamaños del editor.
  Map<String, Object?> serializeLayout() {
    return <String, Object?>{
      'screen': _screen,
      'breakpoint': _breakpoint,
      'snapping': <String, Object?>{
        'enabled': _snappingEnabled,
        'grid': _snapGrid,
      },
      'frame': <String, Object?>{'width': frame.width, 'height': frame.height},
      'nodes': <String, Object?>{
        for (int i = 0; i < currentNodes.length; i++)
          '$i': geometryOf('$i')!.toJson(),
      },
    };
  }

  Map<String, StudioGeometry> _geometryMap() => _geometry
      .putIfAbsent(_screen, () => <String, Map<String, StudioGeometry>>{})
      .putIfAbsent(_breakpoint, () => <String, StudioGeometry>{});

  Set<String> _hiddenSet() => _hidden
      .putIfAbsent(_screen, () => <String, Set<String>>{})
      .putIfAbsent(_breakpoint, () => <String>{});

  Set<String> _lockedSet() => _locked
      .putIfAbsent(_screen, () => <String, Set<String>>{})
      .putIfAbsent(_breakpoint, () => <String>{});

  StudioGeometry _defaultGeometry(String path) {
    final int index = int.tryParse(path.split('.').first) ?? 0;
    return StudioGeometry(
      x: 8 + (index % 4) * 16,
      y: 8 + (index % 8) * 56,
      width: studioDefaultNodeWidth,
      height: studioDefaultNodeHeight,
    );
  }

  StudioGeometry _clampGeometry(StudioGeometry geometry, Size frame) {
    final double width = math.min(
      math.max(
        geometry.width.isFinite ? geometry.width : studioMinNodeWidth,
        studioMinNodeWidth,
      ),
      frame.width,
    );
    final double height = math.min(
      math.max(
        geometry.height.isFinite ? geometry.height : studioMinNodeHeight,
        studioMinNodeHeight,
      ),
      frame.height,
    );
    final double x = math.max(
      0,
      math.min(geometry.x.isFinite ? geometry.x : 0, frame.width - width),
    );
    final double y = math.max(
      0,
      math.min(geometry.y.isFinite ? geometry.y : 0, frame.height - height),
    );
    return StudioGeometry(x: x, y: y, width: width, height: height);
  }

  double _snap(double value) {
    if (!value.isFinite) return 0;
    if (!_snappingEnabled) return value;
    return (value / _snapGrid).round() * _snapGrid;
  }

  // ---------------------------------------------------------------------------
  // T27 — aplicar: feedback de herramienta, fuera del documento y del undo
  // ---------------------------------------------------------------------------

  /// Último resultado de validar/aplicar; `null` antes de la primera acción.
  StudioApplyResult? lastApplyResult;

  List<ValidationIssue> get applyIssues =>
      lastApplyResult?.issues ?? const <ValidationIssue>[];

  List<String> get appliedFiles => lastApplyResult?.written ?? const <String>[];

  /// Ejecuta solo la barrera de validación: no escribe ni cambia el documento.
  void validateDocument() {
    lastApplyResult = _applyCallback(document, write: false);
    notifyListeners();
  }

  /// Valida y aplica: tampoco entra en el historial ni en el snapshot.
  void applyDocument() {
    lastApplyResult = _applyCallback(document, write: true);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // T28 — persistencia: Guardar/Recargar, fuera del documento y del undo
  // ---------------------------------------------------------------------------

  /// Guarda el documento actual. No valida, no compila y no es una edición:
  /// no entra en el snapshot ni en el historial.
  void saveDocument() {
    final StudioSaveResult result = _saveCallback(document);
    _lastSaveResult = result;
    _persistenceStatus = 'Guardado: ${result.path} (${result.bytes} bytes)';
    notifyListeners();
  }

  /// Recarga desde disco y sustituye el documento abierto. `loadDocument` ya
  /// limpia undo/redo, selección y estado de edición; aquí se descarta además
  /// el resultado de Validar/Aplicar anterior, que ya no describe el documento
  /// abierto. Un fallo de carga se propaga sin tocar el estado ni notificar.
  void reloadDocument() {
    final DesignSeed loaded = _reloadCallback();
    lastApplyResult = null;
    _persistenceStatus = 'Recargado: $_designPath';
    loadDocument(loaded);
  }

  /// Sustituye el documento abierto, vuelve a la selección inicial y limpia
  /// por completo el historial (no se puede deshacer hasta otro documento).
  void loadDocument(DesignSeed document) {
    _cancelInteraction();
    _undoStack.clear();
    _redoStack.clear();
    _document = document;
    _screen = _firstScreen(document);
    _breakpoint = designBreakpoints.first;
    _selectedNodePath = '';
    _selectedSkinId = document.skins.isEmpty ? null : document.skins.first.id;
    _selectedProfileId = document.profiles.isEmpty
        ? null
        : document.profiles.first.id;
    _geometry.clear();
    _hidden.clear();
    _locked.clear();
    notifyListeners();
  }
}
