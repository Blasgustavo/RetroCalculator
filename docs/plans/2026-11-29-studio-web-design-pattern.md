# Studio Web Design Pattern — Plan de diseño (V12)

## Contexto
ADR-0018: patrón de diseño del Studio web para la creación y exportación de skins y calculadoras.

## Alcance
- Incluye: arquitectura de componentes, flujo de creación de skin, flujo de creación de calculadora, flujo de exportación, integración con CLI Dart.
- Excluye: implementación completa (se hace en slices posteriores).

## Arquitectura de componentes
```
studio-web/
├── src/
│   ├── components/
│   │   ├── Canvas/          # Konva.js canvas con zoom/pan/grid
│   │   ├── Palette/         # Paleta de componentes (drag source)
│   │   ├── Inspector/       # Editor de props y tokens
│   │   ├── Preview/         # Vista previa de la skin (SpecRenderer en iframe)
│   │   └── Toolbar/         # Guardar/Validar/Compilar/Publicar
│   ├── store/               # Zustand: documento, selección, undo/redo
│   ├── lib/
│   │   ├── schema.ts        # Tipos TS del esquema v2
│   │   ├── validate.ts      # Validación client-side (espejo de validate.dart)
│   │   └── export.ts        # Genera app.design.json
│   └── App.tsx
```

## Flujo de creación de skin
1. Seleccionar skin del dropdown (o crear nueva).
2. Editar tokens (color picker, sliders para spacing/radius).
3. Preview en vivo en el canvas.
4. Validar contraste (≥ 4.5:1) y tamaño táctil (≥ 48 dp).
5. Guardar → actualiza el documento.

## Flujo de creación de calculadora
1. Seleccionar perfil (o crear nuevo).
2. Definir inputs (lista editable).
3. Escribir fórmula con autocompletado (inputs + funciones + constantes).
4. Botón «Probar» con valores de ejemplo → muestra resultado.
5. Guardar → actualiza el documento.

## Flujo de exportación
1. Validar: `dart run tool/design/validate.dart design/app.design.json`.
2. Compilar: `dart run tool/design/compile.dart`.
3. Publicar: `dart run tool/design/publish.dart --channel prod`.
4. La app Flutter consume el catálogo remoto (T44-T48).

## Tareas
- [ ] V12.1 — Scaffold mejorado (layout 3 paneles + toolbar).
- [ ] V12.2 — Canvas con zoom/pan/grid (Konva).
- [ ] V12.3 — Paleta de componentes con drag-and-drop.
- [ ] V12.4 — Inspector visual de tokens (color picker, sliders).
- [ ] V12.5 — Preview en vivo de la skin (iframe con SpecRenderer).
- [ ] V12.6 — Exportación JSON + validación + compilación.
- [ ] V12.7 — Autocompletado de fórmulas y botón «Probar».

## Verificación final
`npm run build`, `npm run lint`, `dart run tool/design/validate.dart`, `dart run tool/design/compile.dart`.

## Riesgos
- Sincronización de esquema entre TS y Dart.
- Preview en vivo requiere renderizar el spec; usar iframe con la app Flutter web.