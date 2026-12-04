# Digital Library Management System

Proyecto académico para *Development for Smart Devices* (10°A BIS). Integra un cliente Flutter para Web y Android, una API REST con AdonisJS 6 y una base MySQL. Open Library se consulta exclusivamente para metadatos y portadas; el inventario y los préstamos son locales.

## Proyectos

- [`digital_library/`](./digital_library/): app Flutter, pruebas y documentación detallada.
- [`digital_library_api/`](./digital_library_api/): API AdonisJS 6, modelos, validación, migraciones y seeder.

Consulta la [guía completa del proyecto](./digital_library/README.md) para objetivos, arquitectura, configuración de MySQL, variables de entorno, endpoints, ejecución, pruebas, evidencias y conclusiones.

## Inicio rápido

1. Configura MySQL y el `.env` local del backend siguiendo su `.env.example`.
2. Desde `digital_library_api/`, ejecuta `node ace migration:run`, `node ace db:seed` y `node ace serve --hmr`.
3. Desde `digital_library/`, ejecuta `flutter pub get` y `flutter run -d edge --web-port=8080` (o Chrome).
4. Inicia sesión con una cuenta demo, importa o crea libros con el administrador y solicita préstamos con el estudiante.

## Seguridad del repositorio

No se deben subir `.env`, `APP_KEY`, contraseñas reales, tokens, archivos de firma Android ni configuraciones locales. El `.gitignore` de la raíz excluye esos archivos y conserva `.env.example` como plantilla.
