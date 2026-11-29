# Studio Web Professional — Plan V13

## Contexto
ADR-0019: Studio web profesional superior a Figma para crear skins y calculadoras.

## Alcance
- Incluye: canvas tipo hoja, formatos predefinidos, exportación de assets, tipografía, OCR, componentes reutilizables, auto-layout.
- Excluye: backend, colaboración en tiempo real.

## Arquitectura
```
studio-web/
├── src/
│   ├── components/
│   │   ├── Canvas/          # Konva.js: artboard, zoom/pan/grid, snap
│   │   ├── Formats/         # Formatos predefinidos (mobile/tablet/desktop/custom)
│   │   ├── Palette/         # Paleta de componentes + assets
│   │   ├── Inspector/       # Props, tokens, tipografía, efectos
│   │   ├── Preview/         # Vista previa en vivo (iframe)
│   │   ├── Export/          # Exportar imágenes/audio/fuentes/JSON
│   │   └── OCR/             # Reconocimiento de texto (Tesseract.js)
│   ├── store/               # Zustand: documento, selección, undo/redo, assets
│   ├── lib/
│   │   ├── schema.ts        # Tipos TS del esquema v2
│   │   ├── validate.ts      # Validación client-side
│   │   ├── export.ts        # Genera app.design.json + assets
│   │   └── ocr.ts           # Tesseract.js wrapper
│   └── App.tsx
```

## Tareas
- [ ] V13.1 — Canvas tipo hoja: artboard con dimensiones, zoom infinito, snap a grid, reglas.
- [ ] V13.2 — Formatos predefinidos: mobile/tablet/desktop/custom con selector.
- [ ] V13.3 — Paleta de componentes: arrastrar, redimensionar, anidar.
- [ ] V13.4 — Inspector visual: color picker, sliders, tipografía (Google Fonts), efectos.
- [ ] V13.5 — Preview en vivo: iframe con SpecRenderer (Flutter web) o WASM.
- [ ] V13.6 — Exportación de assets: imágenes (PNG/WebP/SVG), audio (WAV/MP3), fuentes.
- [ ] V13.7 — OCR: reconocimiento de texto en imágenes (Tesseract.js).
- [ ] V13.8 — Componentes reutilizables: librería, variantes, instancias.
- [ ] V13.9 — Auto-layout: constraints, flex, grid.
- [ ] V13.10 — Exportación JSON + validación + compilación (CLI).

## Verificación final
`npm run build`, `npm run lint`, `npm run test`, `dart run tool/design/validate.dart`, `dart run tool/design/compile.dart`.

## Riesgos
- OCR requiere Tesseract.js (pesado, ~2MB).
- Preview en vivo requiere renderizar el spec; usar iframe con Flutter web o WASM.
- Auto-layout complejo; empezar con flex simple.