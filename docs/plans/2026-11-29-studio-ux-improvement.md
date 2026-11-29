# Studio UX Improvement — Plan de mejora (V12)

## Contexto

El Studio actual (V1–V11) cumple el flujo técnico (validar, compilar, publicar) pero la UX es básica: canvas sin zoom/pan, inspector de texto, sin preview en vivo de la skin y sin paleta visual. El usuario espera una experiencia similar a Figma para crear skins y pasarlas a la app.

## Alcance

- Incluye: canvas con zoom/pan/grid, paleta de componentes visual, inspector de tokens con preview en vivo, vista previa de la skin, exportación directa.
- Excluye: backend, monetización, goldens.

## Arquitectura

- `tool/design/studio/`: mejorar canvas, añadir zoom/pan, paleta visual.
- `lib/core/widgets/spec_renderer.dart`: reutilizar para preview en vivo.
- Tokens: editor visual de color/spacing/radius con preview.

## Tareas (2-5 min cada una)

- [ ] V12.1 — Canvas con zoom y pan (InteractiveViewer).
- [ ] V12.2 — Grid de fondo en el canvas.
- [ ] V12.3 — Paleta de componentes visual (iconos + drag).
- [ ] V12.4 — Inspector de tokens con preview de color.
- [ ] V12.5 — Vista previa de la skin en vivo (SpecRenderer).
- [ ] V12.6 — Exportación directa de skin a la app.

## Verificación final

`flutter analyze`, `flutter test`, `dart run tool/design/validate.dart`, `dart run tool/design/compile.dart`.

## Riesgos

- InteractiveViewer puede conflictar con drag-and-drop existente.
- Preview en vivo puede ser lento; usar debounce.