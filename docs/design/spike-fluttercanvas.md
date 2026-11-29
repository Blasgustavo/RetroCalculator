# Spike fluttercanvas

Criterios evaluados: arrastrar desde paleta, mover/redimensionar, capas, undo/redo, serialización JSON estable, nodos whitelist.

Resultado: se usó fluttercanvas como dev_dependency en el Studio (ADR-0011). El adaptador convierte nodos del canvas a ScreenSpec. El preview y la app comparten SpecRenderer.