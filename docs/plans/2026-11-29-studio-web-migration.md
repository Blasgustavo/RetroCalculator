# Studio Web Migration — Plan de migración (V12)

## Contexto
ADR-0017: migrar el Studio de Flutter a una aplicación web para mejorar la UX (Figma-like). La app Flutter no se modifica; solo el Studio.

## Alcance
- Incluye: app web (React + Vite), canvas con zoom/pan, drag-and-drop, inspector visual, preview en vivo, exportación JSON, integración con validate/compile CLI.
- Excluye: motor de cálculo, app principal, goldens.

## Arquitectura
- `studio-web/` (nuevo): app React con canvas (HTML5 Canvas / Konva.js), inspector, paleta, preview.
- Reutiliza `tool/design/validate.dart` y `tool/design/compile.dart` vía CLI (o WASM).
- `design/app.design.json` sigue siendo la fuente de verdad.

## Tareas
- [ ] V12.1 — Scaffold de la app web (Vite + React + TS).
- [ ] V12.2 — Canvas con zoom/pan (Konva.js).
- [ ] V12.3 — Paleta de componentes y drag-and-drop.
- [ ] V12.4 — Inspector visual de tokens (color picker, sliders).
- [ ] V12.5 — Preview en vivo con SpecRenderer (WASM o iframe).
- [ ] V12.6 — Exportación JSON + validación + compilación.

## Verificación final
`npm run build`, `dart run tool/design/validate.dart`, `dart run tool/design/compile.dart`.

## Riesgos
- Sincronización de esquema entre web y Dart.
- Preview en vivo requiere renderizar el spec; usar iframe con la app Flutter web o WASM.