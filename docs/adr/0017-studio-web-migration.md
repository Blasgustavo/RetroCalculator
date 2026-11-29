# ADR-0017: Migración del Studio a aplicación web

## Estado
Aceptado | 2026-11-29

## Contexto
El Studio actual está implementado en Flutter (`tool/design/studio/`) y corre en Windows/web, pero la UX de edición visual es básica y el ecosistema de editores visuales (drag-and-drop, canvas, paneles) es mucho más maduro en web (React, Vue, Svelte). El usuario espera una experiencia tipo Figma para crear skins y pasarlas a la app.

## Decisión
Migrar el Studio a una aplicación web independiente (HTML/JS/TS) que:
- Genere `design/app.design.json` (misma fuente de verdad).
- Reutilice `tool/design/validate.dart` y `tool/design/compile.dart` como CLI (Dart).
- La app Flutter solo consume el JSON compilado; no se modifica.
- Se despliegue como app web (Vercel/Netlify/Cloudflare Pages).

## Consecuencias
- Positivas: mejor UX, ecosistema web maduro, separación clara entre herramienta y app.
- Negativas: dos codebases (web + Flutter), requiere Node.js en desarrollo, sincronización de esquema.

## Alternativas descartadas
- Mantener Flutter: UX de editores visuales más laboriosa, menos librerías.
- Híbrido con backend: añade complejidad innecesaria; el Studio puede ser 100% client-side.

## Referencias
docs/plans/2026-11-29-studio-web-migration.md