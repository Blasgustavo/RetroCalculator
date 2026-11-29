# ADR-0018: Patrón de diseño del Studio web

## Estado
Aceptado | 2026-11-29

## Contexto
El Studio web (ADR-0017) necesita un patrón de diseño coherente para la interfaz (Figma-like) y un esquema claro para la creación y exportación de skins y calculadoras.

## Decisión
- **Arquitectura de componentes**: React + Zustand (estado) + Konva.js (canvas) + Tailwind (estilos).
- **Layout**: 3 paneles (paleta izquierda, canvas central, inspector derecho) + barra superior (guardar/validar/compilar/publicar).
- **Flujo de creación de skin**: seleccionar tokens → editar colores/spacing/radius → preview en vivo → validar contraste → guardar.
- **Flujo de creación de calculadora**: seleccionar perfil → definir inputs → escribir fórmula (con autocompletado) → probar → guardar.
- **Exportación**: generar `design/app.design.json` → validar con `validate.dart` → compilar con `compile.dart` → publicar con `publish.dart`.
- **Comunicación con Dart**: el Studio web genera JSON; los comandos Dart se ejecutan vía CLI o WASM.

## Consecuencias
- Positivas: UX profesional, separación clara, reutilización de la infraestructura Dart.
- Negativas: dos codebases (web + Flutter), requiere sincronización de esquema.

## Alternativas descartadas
- Canvas con SVG: menos performante para muchos nodos.
- Backend para validación: añade complejidad; la validación puede ser client-side o CLI.

## Referencias
docs/plans/2026-11-29-studio-web-design-pattern.md