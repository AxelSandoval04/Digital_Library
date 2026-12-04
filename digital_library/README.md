# Digital Library Management System

Sistema de gestión de biblioteca digital desarrollado como práctica guiada y entregable de equipo para **Development for Smart Devices, 10°A BIS**. La aplicación móvil/web usa Flutter y consume una API REST construida con AdonisJS 6; el catálogo local, las cuentas y los préstamos se guardan en MySQL.

## Descripción y objetivos

El proyecto permite descubrir libros en Open Library y administrar un inventario propio. Open Library se usa únicamente para consultar metadatos y portadas: los libros importados, las copias disponibles y el ciclo de préstamos pertenecen a la base de datos local.

Objetivos:

- Construir una aplicación Flutter para navegador y Android.
- Crear una API REST con autenticación por bearer token y autorización por roles en el servidor.
- Persistir usuarios, libros y préstamos en MySQL mediante Lucid ORM.
- Aplicar validación de entradas, reglas transaccionales de inventario y respuestas de error controladas.
- Probar las funciones principales de backend y frontend de forma automatizada.

## Equipo y responsabilidades

Completar o ajustar esta tabla con el reparto confirmado por el equipo antes de entregar:

| Integrante | Responsabilidades |
| --- | --- |
| [Nombre del integrante 1] | Backend AdonisJS, API y persistencia |
| [Nombre del integrante 2] | Flutter, pantallas y experiencia de usuario |
| [Nombre del integrante 3] | Pruebas, documentación y presentación |

## Tecnologías

- **Flutter / Dart** y paquete `http`.
- **AdonisJS 6 / TypeScript**, Lucid ORM, VineJS y access tokens.
- **MySQL 8** para usuarios, inventario, copias y préstamos.
- **Open Library Search API** para metadatos y portadas.
- **Edge o Chrome** para Flutter Web; emulador Android para pruebas móviles.

## Arquitectura y directorios

```text
Library/
├── digital_library/                 # Cliente Flutter
│   ├── lib/core/api.dart            # Cliente HTTP, modelos y sesión en memoria
│   ├── lib/features/library_page.dart
│   ├── lib/main.dart                # Login, registro y punto de entrada
│   ├── test/api_test.dart
│   └── android/app/src/debug/AndroidManifest.xml
└── digital_library_api/             # API AdonisJS
    ├── app/controllers/             # Endpoints y controles RBAC
    ├── app/models/                  # User, Book y Loan
    ├── app/queries/                 # Consultas de catálogo, préstamos y dashboard
    ├── app/services/                # Préstamos y Open Library
    ├── app/validators/              # Esquemas VineJS
    ├── database/migrations/         # Migraciones originales y tablas de biblioteca
    ├── database/seeders/demo_seeder.ts
    ├── start/routes.ts
    └── tests/
```

La app conserva el bearer token en memoria mientras está abierta; al recargar la página se inicia una sesión nueva. El backend verifica el token y el rol en cada operación protegida. Ocultar una acción en Flutter no reemplaza la autorización del servidor.

## Funcionalidades

### Cuentas y roles

- Registro público de estudiantes e inicio/cierre de sesión.
- Perfil del usuario autenticado.
- Roles `student` y `administrator`; el registro público siempre asigna `student`.
- El administrador puede consultar usuarios, dashboard, inventario y solicitudes.

### Catálogo y Open Library

- El catálogo muestra libros guardados en MySQL, portadas, copias totales y copias disponibles.
- El administrador puede crear/editar libros locales e importar resultados de Open Library.
- La búsqueda externa consulta la API a través del backend, no directamente desde Flutter.
- El estudiante puede pedir en préstamo libros que ya estén en el catálogo local. Un resultado de Open Library no es un libro inventariado hasta que un administrador lo importe.
- Una importación duplicada responde `409 Conflict`; cada libro importado conserva una `external_key` única.

### Préstamos e inventario

- Solicitudes del estudiante con estado `pending`; no se permiten solicitudes pendientes o aprobadas duplicadas del mismo libro.
- El administrador puede aprobar o rechazar solicitudes y registrar devoluciones.
- La aprobación bloquea la fila del libro dentro de una transacción, compara los préstamos aprobados con `copies` y asigna una fecha de vencimiento de 14 días.
- La devolución marca `returned_at` y cambia el estado a `returned`, liberando una copia.
- La API responde `409 Conflict` si la solicitud duplica un préstamo activo o no hay copias disponibles.

## Requisitos

- Node.js compatible con AdonisJS 6 y npm.
- Flutter SDK y Dart 3.14 o superior, según `pubspec.yaml`.
- MySQL 8.x.
- Edge o Chrome para ejecutar Flutter Web.

## Configuración de MySQL

Abre MySQL con una cuenta administradora y crea las bases de datos y el usuario local. Sustituye `REEMPLAZA_ESTA_CLAVE` por una contraseña local elegida por ti; no la publiques ni la agregues a Git.

```sql
CREATE DATABASE IF NOT EXISTS digital_library
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS digital_library_test
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'library_user'@'localhost'
  IDENTIFIED BY 'REEMPLAZA_ESTA_CLAVE';
CREATE USER IF NOT EXISTS 'library_user'@'127.0.0.1'
  IDENTIFIED BY 'REEMPLAZA_ESTA_CLAVE';

GRANT ALL PRIVILEGES ON digital_library.* TO 'library_user'@'localhost';
GRANT ALL PRIVILEGES ON digital_library.* TO 'library_user'@'127.0.0.1';
GRANT ALL PRIVILEGES ON digital_library_test.* TO 'library_user'@'localhost';
GRANT ALL PRIVILEGES ON digital_library_test.* TO 'library_user'@'127.0.0.1';
FLUSH PRIVILEGES;
```

Si `library_user` ya existe con otra contraseña, `CREATE USER IF NOT EXISTS` no la cambia. En ese caso actualiza la contraseña desde MySQL o usa la contraseña actual en `.env`.

## Backend: instalación y ejecución

Desde PowerShell:

```powershell
cd C:\ruta\a\Library\digital_library_api
npm install
Copy-Item .env.example .env
node ace generate:key
```

Edita `.env` localmente para configurar `APP_KEY`, `DB_USER`, `DB_PASSWORD`, `DB_DATABASE=digital_library` y `DB_TEST_DATABASE=digital_library_test`. No compartas el archivo `.env`.

Para MySQL local 8.4 con `caching_sha2_password`, `DB_ALLOW_PUBLIC_KEY_RETRIEVAL=true` puede ser necesario en desarrollo local. La configuración solo lo permite con `DB_HOST=localhost` o `127.0.0.1` y `NODE_ENV=development`/`test`. No habilites esta opción para una conexión remota o producción; configura TLS o una clave pública confiable.

Ejecuta migraciones, cuentas demo y servidor:

```powershell
node ace migration:run
node ace db:seed
node ace list:routes
node ace serve --hmr
```

La API escucha en `http://localhost:3333`. Las cuentas demo son:

| Rol | Correo | Contraseña |
| --- | --- | --- |
| Administrador | `admin@library.test` | `DemoAdmin123!` |
| Estudiante | `student@library.test` | `DemoStudent123!` |

`node ace db:seed` crea o restablece únicamente estas dos cuentas demo. No agrega automáticamente libros al catálogo; importa o crea libros con el usuario administrador.

### Cuentas creadas antes de corregir el hash

Las cuentas creadas con una versión anterior que cifraba la contraseña antes de guardarla podían quedar con doble hash. El hash no permite recuperar la contraseña original. El código actual registra y cifra correctamente las cuentas nuevas; para una cuenta antigua, restablece la contraseña en el REPL local de Adonis sin enviar la contraseña a nadie:

```powershell
node ace repl
```

Dentro del REPL:

```js
const { default: User } = await import('#models/user')
const { Prompt } = await import('@poppinss/prompts')
const user = await User.findBy('email', 'TU_CORREO')
if (!user) throw new Error('No existe una cuenta con ese correo')
const prompt = new Prompt()
user.password = await prompt.secure('Nueva contraseña (10 caracteres mínimo)')
await user.save()
```

El campo de contraseña se captura de forma oculta y el modelo aplica el hash antes de guardar. Sal del REPL con `exit`.

## Flutter: instalación y ejecución

Abre otra terminal en `digital_library`:

```powershell
cd C:\ruta\a\Library\digital_library
flutter pub get
flutter run -d edge --web-port=8080
```

También se puede usar Chrome si está instalado:

```powershell
flutter run -d chrome --web-port=8080
```

Flutter Web usa `http://localhost:3333/api`; el emulador Android usa `http://10.0.2.2:3333/api`. El manifiesto de `android/app/src/debug/AndroidManifest.xml` permite HTTP sin TLS solo en modo debug. CORS permite el origen `http://localhost:8080`.

Si Flutter no puede borrar `build/flutter_assets` al ejecutar desde OneDrive, cierra las instancias de Edge/Flutter que usen el proyecto y ejecútalo desde una copia local fuera de OneDrive, por ejemplo `C:\dev\digital_library`. Mantén sincronizados los archivos fuente entre ambas copias.

## Flujo recomendado de demostración

1. Inicia MySQL y el backend.
2. Inicia Flutter Web en Edge.
3. Entra como `admin@library.test` y pulsa **Open Library**.
4. Busca un título y usa el botón de importar. La importación guarda el registro en MySQL.
5. Cierra sesión y entra como `student@library.test`.
6. En **Catalog**, solicita el libro importado.
7. Vuelve a entrar como administrador, abre **Manage loans** y aprueba la solicitud.
8. Comprueba el estado y la fecha de vencimiento en préstamos; al devolverlo, la copia vuelve a estar disponible.

## API REST

Las rutas de biblioteca están bajo `/api`; hay 18 endpoints:

| Método | Ruta | Acceso |
| --- | --- | --- |
| `POST` | `/api/auth/register` | Público |
| `POST` | `/api/auth/login` | Público |
| `POST` | `/api/auth/logout` | Autenticado |
| `GET` | `/api/users/me` | Autenticado |
| `GET` | `/api/users` | Administrador |
| `GET` | `/api/books` | Autenticado |
| `GET` | `/api/books/:id` | Autenticado |
| `POST` | `/api/books` | Administrador |
| `PATCH` | `/api/books/:id` | Administrador |
| `GET` | `/api/external-books/search?q=...` | Autenticado |
| `POST` | `/api/books/import` | Administrador |
| `POST` | `/api/loans` | Estudiante |
| `GET` | `/api/loans/me` | Estudiante |
| `GET` | `/api/loans` | Administrador |
| `PATCH` | `/api/loans/:id/approve` | Administrador |
| `PATCH` | `/api/loans/:id/reject` | Administrador |
| `POST` | `/api/loans/:id/return` | Administrador |
| `GET` | `/api/dashboard` | Administrador |

Las rutas privadas requieren `Authorization: Bearer <token>`. VineJS valida los cuerpos; los errores de autenticación, permisos, datos, conflictos y proveedor externo se responden con códigos HTTP controlados (`401`, `403`, `404`, `409`, `422`, `503`).

## Pruebas y análisis

Configura y concede acceso a `digital_library_test` antes de ejecutar pruebas funcionales; el entorno `test` usa esa base (o `DB_TEST_DATABASE`) para evitar escribir en el catálogo de desarrollo.

```powershell
# Backend
cd C:\ruta\a\Library\digital_library_api
node ace test
npm run typecheck
npm run lint

# Flutter
cd C:\ruta\a\Library\digital_library
flutter analyze
flutter test
```

La suite cubre autenticación y perfil, restricciones RBAC `403`, búsqueda Open Library y errores `503`, solicitudes duplicadas `409`, sobrecupo `409`, devolución y disponibilidad. Las pruebas Flutter cubren el cliente HTTP, bearer tokens, errores y pantallas de autenticación.

## Evidencia para la entrega

Agrega capturas propias en una carpeta `docs/screenshots/` y reemplaza estas notas:

- **Login y registro:** mostrar validación y acceso con una cuenta demo.
- **Catálogo local:** mostrar título, portada y disponibilidad.
- **Búsqueda e importación:** mostrar resultados de Open Library y una importación como administrador.
- **Préstamos:** mostrar una solicitud de estudiante, aprobación de administrador y devolución.
- **Dashboard:** mostrar totales con el usuario administrador.

No incluyas contraseñas, tokens, archivos `.env` ni datos personales de terceros en las capturas.

## Conclusiones

El sistema integra una interfaz multiplataforma, una API con autenticación y roles, y una base MySQL que conserva la fuente local de inventario. La búsqueda externa facilita descubrir títulos sin delegar a Open Library las reglas del catálogo o de préstamos. Las transacciones, el control de copias y las pruebas ayudan a evitar duplicados y sobreasignaciones. Como trabajo futuro se pueden incorporar notificaciones de vencimiento, recuperación verificada de contraseña y despliegue con HTTPS.
