# Publicación del catálogo (V7)

El catálogo se publica como archivos estáticos por canal:

- URL base: `https://<host>/<channel>/v<version>/manifest.json`
- Canales: `dev`, `staging`, `prod`
- Sin backend stateful: solo hosting estático (GitHub Pages, Cloudflare Pages, etc.)
- Permisos: lectura pública del canal; escritura solo con la clave privada `CATALOG_PRIVATE_KEY`.

Comando: `dart run tool/design/publish.dart --channel prod`