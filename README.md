# Pier Repostería — App móvil

[![Documentación en DeepWiki](https://img.shields.io/badge/DeepWiki-documentaci%C3%B3n-blue)](https://deepwiki.com/Ennimex/pier-reposteria-app)

Aplicación móvil (Android / iOS) de **Pier Repostería**, una pastelería con venta
en línea. Permite a los clientes explorar el catálogo, guardar favoritos, armar
su carrito, pagar con tarjeta, dar seguimiento a sus pedidos, dejar reseñas y
solicitar reembolsos o levantar quejas. Incluye además un **módulo de repartidor**
para gestionar entregas y una **vinculación con Alexa** para consultar pedidos por
voz.

La app consume el backend de Pier (Node + Express) desplegado en Render; no
contiene lógica de negocio del lado del servidor.

## Equipo y roles

| Integrante | Rol (Scrumban) | Responsabilidades |
|---|---|---|
| Pedro ([@PedroRubioo](https://github.com/PedroRubioo)) | Product Owner · DevOps / Release Engineer | Define y prioriza las épicas del backlog. Ambientes, firma y publicación de liberaciones, pipeline de CI/CD y monitoreo. Revisa y aprueba los Pull Requests hacia `main`. Responsable del backend (API) que consume la app. |
| Alexander ([@Ennimex](https://github.com/Ennimex)) | Desarrollo móvil · QA · Documentación técnica | Implementa las historias de la app en Flutter y la arquitectura MVVM. Pruebas unitarias, de widget y de integración. Versionado, README y documentación técnica. |

El responsable de cada actividad aparece como *Assignee* en su issue y en el
[tablero de planeación](https://github.com/users/Ennimex/projects/2).

## Stack

| Capa | Tecnología |
|---|---|
| Framework | Flutter (Dart 3.x) |
| Estado | `provider` |
| Navegación | `go_router` |
| HTTP | `http` |
| Pagos | `flutter_stripe` (Stripe Payment Sheet) |
| Autenticación | JWT propio + `google_sign_in` (OAuth de Google) |
| Sesión local | `shared_preferences` |
| Backend | Node + Express + PostgreSQL, desplegado en Render |

## Estructura de carpetas

```
pier-reposteria-app/
├── lib/                   # Código de la app (detalle abajo)
├── test/                  # Pruebas que corren sin red: unitarias, de aceptación y de esfuerzo
│   └── fakes/             # FakeApiClient: doble del backend para probar sin internet
├── integration_test/      # Pruebas de integración en emulador o celular
├── android/  ios/         # Proyectos nativos; la firma de release se configura en android/
├── assets/                # Imágenes y recursos de la app
├── docs/                  # Documentos de evidencias de la materia
├── .github/               # Plantillas de Pull Request e issues; workflows de GitHub Actions
├── analysis_options.yaml  # Reglas de flutter analyze
├── pubspec.yaml           # Dependencias y versión de la app (SemVer)
└── linux/ macos/ web/ windows/   # Generados por Flutter; no se usan en este proyecto
```

Dentro de `lib/`:

```
lib/
├── config/            # api_constants (rutas del backend), datos del negocio, strings
├── utils/             # Validadores, formateadores, logger, helpers
├── routing/           # Configuración de go_router
├── domain/
│   └── models/        # Modelos de dominio (producto, pedido, usuario, …)
├── data/              # Capa de datos: lo único que conoce el backend
│   ├── services/      # Bajo nivel: ApiClient (interfaz), ApiService, almacenamiento,
│   │                  # notificaciones
│   └── repositories/  # Un repositorio por dominio (auth, productos, carrito, pedidos, …)
└── ui/                # Capa de UI
    ├── core/
    │   ├── themes/    # Tema visual (incluye temas de temporada)
    │   ├── ui/        # Widgets reutilizables
    │   └── state/     # ChangeNotifiers globales (auth, carrito, pedidos, …)
    └── <función>/     # auth, home, products, cart, checkout, orders, …
        ├── widgets/   # Pantallas (*_screen.dart) y widgets de esa función
        └── view_model/  # Un ViewModel por pantalla
```

La app sigue la arquitectura MVVM de la
[guía oficial de Flutter](https://docs.flutter.dev/app-architecture). Las capas, el
diagrama y los patrones de diseño (Singleton, Factory, Repository y Observer), cada uno
con el archivo donde está, se explican en **[docs/ARQUITECTURA.md](docs/ARQUITECTURA.md)**:

- **data** es la única capa que habla con el backend. Las pantallas y los ViewModels
  piden los datos a un repositorio; fuera de `lib/data/` solo `main.dart` crea el
  `ApiService` (un Singleton) y nadie más importa `ApiConstants`.
- Cada repositorio recibe el `ApiClient` en su constructor
  (`XRepositoryRemote({required ApiClient api})`) y `lib/config/dependencies.dart` los
  registra una sola vez; en las pruebas se usa `test/fakes/fake_api_client.dart`.
- **ui** pinta y navega: cada pantalla tiene su ViewModel en `ui/<función>/view_model/`
  y el estado global vive en `ui/core/state`.
- Los imports son absolutos: `package:pier_reposteria/...`.

## Requisitos previos

- Flutter 3.44.4 (canal `stable`), que incluye Dart 3.12. Es la versión con la que
  se genera `pubspec.lock`; versiones 3.x más nuevas también compilan el proyecto.
- JDK 21 (Temurin) para compilar Android: `android/app/build.gradle.kts` usa
  `JavaVersion.VERSION_21` y Gradle 8.14.
- Android Studio o las herramientas de línea de comandos de Android (SDK y un
  emulador, o un dispositivo físico con depuración USB).
- Xcode (solo para compilar iOS, desde macOS).
- Acceso a internet: la app apunta al backend en Render.

## Cómo correr el proyecto

```bash
git clone https://github.com/Ennimex/pier-reposteria-app.git
cd pier-reposteria-app
flutter pub get
flutter devices          # identifica tu dispositivo o emulador
flutter run -d <device-id>
```

### Ambientes

Hay un *flavor* por ambiente. Cada uno se instala como una app aparte (los tres
pueden convivir en el mismo teléfono) y apunta a su backend:

| Ambiente | Comando | Paquete | Nombre en el launcher | Backend |
|---|---|---|---|---|
| prod (por defecto) | `flutter run` (o `--flavor prod`) | `mx.com.pierreposteria` | Pier Repostería | `https://pier-reposteria-backend.onrender.com/api` |
| dev | `flutter run --flavor dev` | `mx.com.pierreposteria.dev` | Pier DEV | Backend local, `http://10.0.2.2:3000/api` (localhost de la PC visto desde el emulador) |
| staging | `flutter run --flavor staging` | `mx.com.pierreposteria.staging` | Pier STAGING | Producción, mientras no exista un backend de staging |

Sin `--flavor` se compila prod (`default-flavor` en `pubspec.yaml`), así que
`flutter run`, `flutter build apk` y el CI funcionan igual que antes; el APK sale
como `build/app/outputs/flutter-apk/app-<flavor>-<modo>.apk`. En VS Code hay un
lanzador por ambiente en `.vscode/launch.json`.

El inicio con Google valida el paquete y la huella SHA-1 de la llave con que se
firmó la app: cada computadora necesita registrar en Google Cloud los tres
paquetes (`mx.com.pierreposteria`, `.dev` y `.staging`) con su SHA-1
(`./gradlew signingReport` dentro de `android/`); si falta, el botón de Google
da `ApiException: 10`. Los flavors son solo para Android; iOS necesitaría sus
*schemes* en Xcode.

`--dart-define=AMBIENTE=dev|staging|prod` también elige el backend y tiene
prioridad sobre el flavor.

En un celular físico, `10.0.2.2` no llega a la PC: usa la IP de la PC en la red
con `--dart-define=API_BASE_URL`, que tiene prioridad sobre el ambiente:

```bash
flutter run --flavor dev --dart-define=API_BASE_URL=http://192.168.1.50:3000/api
```

El backend local usa http, que Android solo permite en los builds debug. Al
arrancar, en debug, el log muestra el ambiente y la URL en uso.

Comprobaciones antes de abrir un Pull Request (qué revisa cada una, en
[Pruebas](#pruebas)):

```bash
flutter analyze
flutter test
```

Para pagos de prueba con Stripe usa la tarjeta `4242 4242 4242 4242` con cualquier
fecha futura y CVC.

### Firma de release

Los APK de release se firman con la llave del equipo (`pier-release.jks`), que
**nunca** se sube al repositorio: vive fuera de él, con una copia de respaldo en
un lugar seguro (si se pierde, la app ya no se puede actualizar en Google Play).
Para firmar en una computadora, crea `android/key.properties` (Git lo ignora):

```properties
storeFile=C:/ruta/a/pier-release.jks
storePassword=<contraseña>
keyAlias=pier
keyPassword=<contraseña>
```

`storeFile` va con ruta absoluta y diagonales `/`. Sin ese archivo el release
se firma con la llave de depuración, así que compilar no depende de tenerla.
En GitHub Actions solo `release.yml` arma el archivo, con los secretos del
repositorio ([docs/LIBERACION.md](docs/LIBERACION.md)). Para comprobar la firma:

```bash
flutter build apk --release
apksigner verify --print-certs build/app/outputs/flutter-apk/app-prod-release.apk
```

El certificado debe ser el del equipo y no `Android Debug`. Su SHA-1 también se
registra en Google Cloud para `mx.com.pierreposteria`; si falta, el inicio con
Google falla en los APK de release.

## Pruebas

Cada historia del tablero tiene sus pruebas en el mismo sprint en que se entrega.
Las actividades de prueba son los issues con la etiqueta `prueba` y el título en
MAYÚSCULAS (#15 a #17 y #52 a #72); cada una dice qué historias cubre.

Todas corren encadenadas en **`pipeline.yml`** con cada Pull Request hacia
`develop` o `main` y cada push a esas ramas: cada etapa empieza solo si pasaron las anteriores,
y el job final **Evidencias y decisión** escribe una tabla con el resultado y
las métricas de cada etapa y falla si alguna no pasó.

```
unitarias ─────────┐                ┌─ integración ─┐     ┌─ rendimiento ─┐
                   ├─► aceptación ──┤               ├─────┤               ├─► evidencias y decisión
análisis estático ─┘                └─ regresión ───┘     └─ esfuerzo ────┘
```

| Tipo | Qué comprueba | Dónde vive | Cuándo corre |
|---|---|---|---|
| Unitarias | Validadores, providers, repositorios y ViewModels, sin red, con `FakeApiClient` | `test/unitarias/<épica>/` | Etapa 1 del pipeline (`unitarias.yml`) |
| Análisis de código estático | Errores, malas prácticas y vulnerabilidades, sin ejecutar la app | `flutter analyze` y SonarCloud | Etapa 1 del pipeline (`analisis-estatico.yml`) |
| Aceptación | Escenarios Gherkin automatizados como pruebas de widget, una por escenario, y el flujo principal #34 → #35 → #36 (inicio de sesión, carrito y checkout) en emulador Android con `FakeApiClient`, con una captura por paso | `test/aceptacion/<épica>/` e `integration_test/aceptacion/` | Etapa 2 del pipeline (`aceptacion.yml`) |
| Integración | Smoke tests del login y catálogo con `FakeApiClient` en emulador Android; la API real del backend contra el entorno aislado (health, catálogo con `Product.fromJson`, categorías e inicio de sesión), y tres flujos en emulador contra el entorno aislado: el de compra (login → producto con existencias → carrito → «Finalizar Pedido», sin el pago), del catálogo a la reseña (busca el producto del pedido completado de la semilla, ve el pedido en el historial y lo califica: sale como «Compra verificada») y la entrega con su reembolso (el repartidor de la semilla se pone disponible, toma el pedido a domicilio, sale en camino, avisa que llegó y lo entrega; el cliente pide el reembolso y la solicitud queda pendiente) | `integration_test/app_smoke_test.dart`, `test/api/` e `integration_test/flujos/` | Etapa 3 del pipeline (`integracion.yml`) |
| Flujo de compra real | El flujo de compra (login → carrito → checkout → intento de pago) contra el servidor real con una cuenta de prueba, en emulador Android | `integration_test/flujos/` | A mano (`flujo-compra.yml`) y en la regresión completa |
| Regresión | Las pruebas de cada bug ya corregido, con la etiqueta `regresion` (`dart_test.yaml`) | `test/` (las que llevan la etiqueta) y `test/regresion/` | Etapa 3 del pipeline, martes 09:30, cada tag y a mano (`regresion.yml`) |
| Regresión completa | Toda la suite acumulada sobre la rama o tag, con el flujo de compra real, y el APK (menos rendimiento, que necesita el celular físico) | `test/`, `integration_test/app_smoke_test.dart` e `integration_test/flujos/` | Martes 09:30 de México (15:30 UTC), cada tag y a mano (`regresion-completa.yml`) |
| Rendimiento | Peso del APK (+10 % máximo); arranque en frío en emulador contra el entorno aislado: este cambio y develop se turnan en el mismo emulador (7 rondas; en cada una se instala cada app desde cero, se descarta su primera apertura y se cuenta la segunda con `am start -W`) y se comparan sus medianas; el APK de develop lo guarda cada push a develop (14 días) y, si no hay uno vigente, decide la línea base fija con 7 aperturas. Carga normal de la API con k6 (p95). Un tiempo falla solo si sube más de 20 % y además más de 25 ms (contra develop o contra su línea base) | `tool/arranque_alternado.sh`, `tool/arranque_en_frio.sh`, `pruebas/k6/rendimiento.js` y `tool/linea_base_rendimiento.json` | Etapa 4 del pipeline, cada tag y a mano (`rendimiento.yml`) |
| Rendimiento en el celular | Arranque y fluidez del catálogo en el Samsung SM-N975U, en modo profile (#61) | `integration_test/rendimiento/` | A mano, con un runner propio (`rendimiento-celular.yml`) |
| Entorno de liberación | El candidato de liberación (APK en modo release apuntando al entorno aislado) instalado en emulador Android: abre, carga el catálogo e inicia sesión con la cuenta de la semilla. Como en release no hay `integration_test`, el smoke maneja la app con `adb` y lee la pantalla con `uiautomator`, con una captura por paso | `tool/smoke_liberacion.dart` y `tool/resumen/smoke_liberacion.dart` | Antes de publicar cada tag y a mano en modo ensayo (`release.yml`) |
| Esfuerzo | 1,000 toques de monkey en cada Pull Request (5,000 con «completo» o a mano) sobre la app apuntando al entorno aislado, con cierres y congelamientos contados en logcat y la recuperación (reabre en frío y `/api/health` responde 200); esfuerzo de la API con k6 (subir, sostener, pico y recuperación) contra el entorno aislado | `pruebas/k6/esfuerzo.js` y `tool/arranque_en_frio.sh` | Etapa 4 del pipeline y a mano (`esfuerzo.yml`) |
| Volumen de datos | Carrito de 100 artículos y catálogo de 1,000 productos con `FakeApiClient` (#70): bajar hasta el final pide sus 50 páginas una vez cada una, sin repetir productos y con los agotados al final; la búsqueda pregunta una sola vez al dejar de teclear y trae solo lo que coincide | `test/esfuerzo/` (etiqueta `esfuerzo`) | Etapa de esfuerzo del pipeline (`esfuerzo.yml`, trabajo «Volumen de datos») |

Herramientas: `flutter_test` e `integration_test` (vienen con el SDK), SonarCloud,
`reactivecircus/android-emulator-runner` y GitHub Actions. Los trabajos que
compilan el APK liberan disco antes (`.github/actions/liberar-disco`: quita .NET,
Haskell, CodeQL y Boost de la imagen, nunca el SDK de Android). Las pruebas unitarias
viven en `test/unitarias/`, con una carpeta por épica (`auth`, `catalogo`,
`carrito_checkout`, `pedidos`, `resenas`, `reembolsos_quejas`, `repartidor`,
`alexa`, `comun` para lo transversal y `ci` para el script de resultados de
los pipelines); las de widget de cada pantalla, en
`test/widget/`. El smoke test de integración también usa `FakeApiClient`, por
lo que no contacta el backend ni requiere credenciales. El flujo de compra de
`integration_test/flujos/` (#58) sí usa el servidor real: inicia sesión con la
cuenta de prueba de los secretos `USUARIO_PRUEBA` y `CLAVE_PRUEBA`, crea el
intento de pago en Stripe (modo de prueba) y cierra la hoja sin pagar, así que
no crea pedidos; sin esas credenciales se omite, y el escenario del pago se omite
fuera del horario de la tienda. Del catálogo a la reseña
(`integration_test/flujos/catalogo_resena_test.dart`, #65) corre solo contra el
entorno aislado, con la cuenta de la semilla: contra el servidor real se omite,
porque deja una reseña que no se puede borrar. La entrega con su reembolso
(`integration_test/flujos/entrega_reembolso_test.dart`, #69) también corre solo
ahí: además de la cuenta de la semilla, inicia sesión con su repartidor
(`REPARTIDOR_PRUEBA` y `CLAVE_REPARTIDOR_PRUEBA`).
El análisis usa las reglas de `very_good_analysis`; las excepciones y su motivo
están en `analysis_options.yaml`. El workflow `analisis-estatico.yml` compara el resultado con el
baseline de `tool/check_analysis.sh` (0 errores, 0 warnings y 151 infos, medido
con Flutter 3.44.4, la versión del CI) y falla si empeora; al corregir avisos,
el baseline se baja en el mismo Pull Request.
Para ejecutar localmente:

```bash
flutter test                     # unitarias, aceptación, regresión y esfuerzo
flutter test --coverage          # igual, con reporte en coverage/lcov.info
flutter test --tags regresion    # solo las pruebas de los bugs ya corregidos
flutter test integration_test/app_smoke_test.dart   # smoke tests, con emulador o celular
flutter drive --driver=test_driver/aceptacion_driver.dart --target=integration_test/aceptacion/flujo_principal_test.dart   # flujo principal con capturas en build/resultados/
flutter test integration_test/flujos --dart-define=USUARIO_PRUEBA=<correo> --dart-define=CLAVE_PRUEBA=<clave>   # flujo de compra contra el servidor real
```

### Entorno aislado de pruebas

Las pruebas del pipeline que necesitan servidor (API, k6, los flujos de compra,
reseña y entrega en el emulador, monkey y el arranque en frío) y las del entorno de liberación
(`release.yml`) no usan producción: corren
contra la API del backend y su base de datos en contenedores desechables, con
datos ficticios. Lo genera `tool/entorno_pruebas.sh`, el mismo script que usa
el pipeline; solo hace falta Docker:

```bash
bash tool/entorno_pruebas.sh levantar   # descarga el backend en .backend/, construye y espera a que esté sano
flutter test --tags api --run-skipped --dart-define=API_BASE_URL=http://localhost:3000/api   # pruebas de la API
k6 run --env API_BASE_URL=http://localhost:3000/api pruebas/k6/rendimiento.js                # carga normal
flutter test integration_test/flujos/compra_test.dart --plain-name "Escenario: del inicio de sesión al checkout" --dart-define=API_BASE_URL=http://10.0.2.2:3000/api --dart-define=USUARIO_PRUEBA=cliente@pier.test --dart-define=CLAVE_PRUEBA=Chocoflan-Prueba-2026   # flujo de compra, con el emulador encendido
flutter test integration_test/flujos/catalogo_resena_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000/api --dart-define=USUARIO_PRUEBA=cliente@pier.test --dart-define=CLAVE_PRUEBA=Chocoflan-Prueba-2026   # del catálogo a la reseña (una vez por entorno: la reseña se queda en la base)
flutter test integration_test/flujos/entrega_reembolso_test.dart --dart-define=API_BASE_URL=http://10.0.2.2:3000/api --dart-define=USUARIO_PRUEBA=cliente@pier.test --dart-define=CLAVE_PRUEBA=Chocoflan-Prueba-2026 --dart-define=REPARTIDOR_PRUEBA=repartidor@pier.test --dart-define=CLAVE_REPARTIDOR_PRUEBA=Repartidor-Prueba-2026   # entrega y reembolso (una vez por entorno: el pedido queda entregado)
bash tool/arranque_en_frio.sh mx.com.pierreposteria 5 build/resultados/arranque_en_frio.txt   # arranque en frío de la app ya instalada
bash tool/arranque_alternado.sh mx.com.pierreposteria 7 build/app/outputs/flutter-apk/app-prod-debug.apk build/resultados develop.apk   # este APK contra el de develop, alternados (sin develop.apk: solo este)
flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:3000/api && adb install -r build/app/outputs/flutter-apk/app-prod-release.apk   # candidato de liberación
dart run tool/smoke_liberacion.dart mx.com.pierreposteria build/resultados/smoke_liberacion --usuario cliente@pier.test --clave Chocoflan-Prueba-2026 --producto Chocoflan --saludo "Hola, Cliente"   # smoke del candidato
bash tool/entorno_pruebas.sh bajar      # apaga y borra los contenedores
```

| Pieza | Qué es |
|---|---|
| `docker/backend.version` | El commit del backend (`PedroRubioo/pier-reposteria-backend`) que se prueba: el mismo en todas las corridas |
| `docker/backend.Dockerfile` | La API: `node:22-alpine`, `npm ci --omit=dev`, usuario `node` |
| `docker/base.Dockerfile` | PostgreSQL 17 con las migraciones del backend y la semilla |
| `docker/semilla/semilla_pruebas.sql` | 1 cliente ficticio (`cliente@pier.test`) con un pedido completado y otro a domicilio pagado y listo para salir (`PIER-PRUEBA-0002`), cada uno de 1 «Pastel de tres leches»; 1 repartidor (`repartidor@pier.test`) sin disponibilidad; 2 categorías y 4 productos, uno agotado |
| `docker/compose.pruebas.yml` | Los dos servicios con sus healthchecks; la API en `http://localhost:3000/api` (desde el emulador, `http://10.0.2.2:3000/api`) |
| `.github/actions/entorno-aislado` | Lo mismo para los jobs del pipeline: cada uno levanta su propio entorno |

Los pagos quedan fuera del entorno aislado (la llave de Stripe es ficticia). El
backend limita a 3,000 peticiones cada 15 minutos por IP: las cargas de k6 están
calculadas para quedar debajo y cuentan los 429 para que no pasen desapercibidos.

Cada tipo de prueba tiene su propio workflow en `.github/workflows/`, con la
explicación de qué prueba, cuándo corre y qué pasa si falla en los comentarios
del archivo; `pipeline.yml` los llama como workflows reutilizables
(`workflow_call`) y cada uno se puede lanzar también solo, a mano.

**Resultados.** Cada workflow muestra sus resultados en la página de la corrida
(**Actions → corrida → Summary**), sin descargar artifacts: totales y cobertura
por carpeta en unitarias; cada escenario con ✅/❌ en aceptación, integración y
volumen; la tabla contra la línea base y los avisos por regla en análisis
estático; el peso del APK, el arranque en frío y k6 contra su línea base en
rendimiento; cierres y congelamientos de monkey (contados en logcat) y su
recuperación en esfuerzo, y una fila por etapa en la regresión completa. En el pipeline, arriba
de todo va la tabla de evidencias; si algo falla, muestra la prueba con su
archivo, línea y error. Los arma `tool/resumen_pruebas.dart` a partir de lo que
deja cada paso (por ejemplo,
`flutter test --file-reporter json:build/resultados/unitarias.json`). Los
reportes, las capturas del emulador, la bitácora de monkey y los APK quedan
como artifacts; `evidencias-pipeline-<número>` los junta todos. El de análisis
estático requiere configurar `SONAR_TOKEN` como secreto del repositorio
y `SONAR_PROJECT_KEY` como variable del repositorio. El análisis espera el
resultado del quality gate de SonarCloud; el quality gate y su umbral de
cobertura deben configurarse en SonarCloud conforme a los criterios del proyecto.
El plan de SonarCloud de la organización solo da el quality gate de `main` y de
los Pull Requests: en un push a `develop`, el análisis se sube sin esperarlo,
porque ese cambio ya lo pasó en su Pull Request, y el resumen lo dice. En los
Pull Requests y en el push a `main` el quality gate es obligatorio.

## Estrategia de ramas

Desde el 25-oct-2026 los cambios pasan por una rama de integración antes de
llegar a la versión estable:

```
feature/<descripción> ──PR──► develop ──PR──► main ──► tag vX.Y.Z
                                ▲               │
                                └── hotfix/* ◄──┘ (sale de main)
```

| Rama | Regla |
|---|---|
| `main` | La versión estable. Solo recibe Pull Requests desde `develop` o desde `hotfix/*`, y de ahí salen los tags `vX.Y.Z` que publica `release.yml`. |
| `develop` | La integración. Recibe Pull Requests desde `feature/*`. |
| `feature/<descripción>` | Sale de `develop` y regresa por Pull Request (por ejemplo `feature/flujo-develop`). |
| `hotfix/<descripción>` | Sale de `main` para urgencias y se integra a `main` y a `develop`. |

- Cada Pull Request necesita el pipeline en verde (`pipeline.yml`, que corre en
  los Pull Requests y pushes de `main` y `develop`) y **una aprobación** de otro
  integrante. `main` y `develop` están **protegidas**: no se puede hacer push
  directo ni force push.
- Cada Pull Request enlaza el issue que resuelve (`Closes #N`) para mantener la
  trazabilidad entre tablero, issue, rama, Pull Request y commit.
- Las ramas anteriores (`feat/`, `fix/`, `test/`, `docs/`, `refactor/` y las
  `feature/*` que salían de `main`) son del flujo previo, GitHub Flow, en el
  que todo cambio iba directo a `main`.

## Convención de commits (Conventional Commits)

Formato: `<tipo>(<ámbito opcional>): <descripción en minúsculas>`

El cuerpo del commit cita el issue en el que se trabaja con `Refs #N`. El
`Closes #N` que cierra el issue va en la descripción del Pull Request, no en el
commit.

| Tipo | Uso |
|---|---|
| `feat` | Nueva funcionalidad visible para el usuario |
| `fix` | Corrección de un error |
| `docs` | Solo documentación |
| `chore` | Mantenimiento, configuración, dependencias |
| `ci` | Cambios en workflows de GitHub Actions |
| `test` | Agregar o corregir pruebas |
| `refactor` | Cambio interno sin alterar comportamiento |
| `build` | Cambios de compilación, firma o versionado |

Ejemplos:

```
feat(checkout): mostrar resumen antes de pagar
fix(auth): manejar token expirado al reabrir la app
build: subir versión a 1.1.0+2
ci: ejecutar analyze y test en cada pull request

docs: completar el README con la estrategia de pruebas

Refs #73
```

## Definición de terminado

Una historia o una tarea está terminada cuando:

1. Cumple todos sus criterios de aceptación.
2. Su Pull Request hacia `develop` (o hacia `main` si es un `hotfix/*`) declara `Closes #N` y fue aprobado por el compañero.
3. `flutter analyze` no reporta errores ni avisos nuevos respecto a la rama de destino.
4. `flutter test` pasa en verde, y el cambio agrega o actualiza pruebas cuando toca lógica.
5. No introduce secretos: sin llaves, tokens, keystores, `key.properties` ni archivos `.env`.
6. Se probó en dispositivo físico o emulador, y el Pull Request anota qué se probó.
7. El Pull Request está mezclado, el issue cerrado y la tarjeta en Done.

Una liberación está terminada cuando, además:

8. `main` lleva un tag SemVer `vX.Y.Z` que coincide con `pubspec.yaml`.
9. Existe un APK firmado con la llave de release, generado desde ese tag.

## Versionado (SemVer)

La versión vive en `version:` de `pubspec.yaml` con el formato
`MAJOR.MINOR.PATCH+BUILD` (por ejemplo `1.1.0+2`). Gradle toma de ahí
`versionName` y `versionCode`.

| Parte | Cuándo sube |
|---|---|
| `MAJOR` | Cambio incompatible: obliga a reinstalar o rompe el contrato con el backend |
| `MINOR` | Funcionalidad nueva que no rompe lo anterior |
| `PATCH` | Corrección de errores sin funcionalidad nueva |
| `+BUILD` | Sube en **cada** build de liberación, aunque lo demás no cambie (Google Play exige un `versionCode` creciente) |

Al subir la versión se cambian, en el mismo commit, `pubspec.yaml` y
`lib/config/app_version.dart` (la copia que muestra la pantalla "Más").
`test/app_version_test.dart` falla si dejan de coincidir.

Flujo de liberación:

1. Pull Request `build: subir versión a X.Y.Z+N` hacia `develop` y, después,
   el Pull Request `develop` → `main`.
2. Con el PR mezclado, crear el tag sobre `main`:
   `git tag vX.Y.Z && git push origin vX.Y.Z`.
3. El tag `v*` dispara **Publicar versión** (`release.yml`): primero prueba el
   candidato de liberación (APK de release contra el entorno aislado, en
   emulador) y, si pasa y se aprueba en el Environment `produccion`, publica el
   APK firmado en GitHub Releases y revisa que producción responda. Los
   secretos que necesita, el Environment y la estrategia canary están en
   [docs/LIBERACION.md](docs/LIBERACION.md) (#22, #203); las notas escritas a
   mano de cada versión, con el texto de «Novedades» para Play Console, en
   [docs/NOTAS_VERSION.md](docs/NOTAS_VERSION.md). El mismo tag dispara
   **iOS y TestFlight** (`ios.yml`): compila la app para iPhone en una Mac de
   GitHub y, con la misma aprobación, la sube a TestFlight
   ([docs/APP_STORE.md](docs/APP_STORE.md)).
4. La versión avanza del canary al 100 % solo si cumple las métricas de
   [docs/SLO.md](docs/SLO.md) (#24): *crash-free sessions*, ANR, arranque en
   frío y errores en el pago, con su dashboard en Sentry.

## Calendario de sprints

Sprints de dos semanas, de miércoles a martes. La entrega y revisión de cada
sprint es el **martes de cierre**, día en que coinciden las clases de Desarrollo
Móvil Integral (14:10-15:50) y Gestión del Proceso de Desarrollo de Software
(15:50-17:30). Los bloqueos se atienden en las asesorías: martes 12:30 (Gestión)
y miércoles 13:20 (Móvil).

| Sprint | Inicio | Cierre y entrega | Objetivo | Producto verificable |
|---|---|---|---|---|
| 0 | 16-sep-2026 | 29-sep-2026 | Preparación | Repositorio y tablero configurados, entorno Flutter, MVVM y SemVer en main por PR, Definición de terminado y documento de evidencias |
| 1 | 30-sep-2026 | 13-oct-2026 | Habilitar el pipeline | APK firmado con keystore propio y ambientes dev/staging/prod separados |
| 2 | 14-oct-2026 | 27-oct-2026 | Calidad y pruebas | Pipeline en verde con pruebas y quality gate de SonarCloud en cada PR |
| 3 | 28-oct-2026 | 10-nov-2026 | Liberación y monitoreo | APK en GitHub Releases con Sentry activo y métricas definidas |
| 4 | 11-nov-2026 | 24-nov-2026 | Catálogo, pedidos y reseñas | Pruebas automatizadas de #2, #4 y #5 en verde y APK del sprint en Releases |
| 5 | 25-nov-2026 | 08-dic-2026 | Reembolsos, repartidor y Alexa | Pruebas de #6, #7 y #8 en verde, APK en Releases y versión candidata para el canal interno de Play |

El Sprint 0 es de preparación: configura el repositorio, el tablero, el entorno y
la arquitectura antes de empezar a construir el pipeline.

Cada sprint es un milestone del repositorio y una iteración del tablero. El
cronograma tipo Gantt está en la vista **Cronograma** del tablero.

## Enlaces

- Tablero de planeación (GitHub Projects): https://github.com/users/Ennimex/projects/2
- Arquitectura y patrones de diseño: [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md)
- Documentación técnica en DeepWiki: https://deepwiki.com/Ennimex/pier-reposteria-app
  (se genera desde el código; la estructura de páginas está en `.devin/wiki.json`)
- Documento de evidencias (Actividad 2): [docs/ACTIVIDAD2_EVIDENCIAS.pdf](docs/ACTIVIDAD2_EVIDENCIAS.pdf)
- Backend: https://github.com/PedroRubioo/pier-reposteria-backend
