# RetroDesign Studio — Documentación

## Esquema v2
`design/app.design.json` es la única fuente de verdad.

## Comandos
- `dart run tool/design/validate.dart` → `✓ válido` o errores numerados.
- `dart run tool/design/compile.dart` → genera artefactos (idempotente).
- `dart run tool/design/publish.dart --channel prod` → publica versión firmada.

## Regla
El diseño nunca contiene lógica de cálculo. Las fórmulas son declarativas y se validan en build-time y runtime.