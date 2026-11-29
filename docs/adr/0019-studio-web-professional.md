# ADR-0019: Studio web profesional (superior a Figma)

## Estado
Aceptado | 2026-11-29

## Contexto
El Studio actual (Flutter + web scaffold) es básico: canvas sin zoom real, sin formatos predefinidos, sin exportación de assets, sin tipografía avanzada, sin OCR. El usuario espera una herramienta profesional tipo Figma/Canva para crear skins y calculadoras.

## Decisión
Construir el Studio web como una aplicación profesional con:
- **Canvas tipo hoja**: artboard con dimensiones reales, zoom infinito, snap a grid, reglas.
- **Formatos predefinidos**: mobile (360×640), tablet (768×1024), desktop (1280×720), custom.
- **Exportación de assets**: imágenes (PNG/WebP/SVG), audio (WAV/MP3), fuentes.
- **Tipografía avanzada**: selector de Google Fonts, pesos, tamaños, line-height, letter-spacing.
- **OCR**: reconocimiento de texto en imágenes importadas (Tesseract.js).
- **Componentes reutilizables**: librería de componentes, variantes, instancias.
- **Auto-layout**: constraints, flex, grid (como Figma).
- **Colaboración**: exportar/importar JSON, compartir por URL.

## Consecuencias
- Positivas: UX profesional, herramienta competitiva, flujo completo de creación.
- Negativas: proyecto grande, requiere múltiples slices, dependencias web (Konva, Tesseract, etc.).

## Alternativas descartadas
- Mantener Flutter Studio: UX de editores visuales más laboriosa.
- Usar Figma directamente: no genera nuestro esquema JSON.

## Referencias
docs/plans/2026-11-29-studio-web-professional.md