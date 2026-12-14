# Publicar en iPhone: TestFlight y App Store

Lo que pide Apple para probar Pier Repostería en iPhone por TestFlight y, después,
publicarla en la App Store: qué ya está, qué falta y quién lo hace, en orden.
No hay Mac en el equipo: todo lo de iOS se compila, se firma y se sube desde
GitHub Actions (`.github/workflows/ios.yml`). La estrategia de versiones y el
Environment `produccion` son los de [LIBERACION.md](LIBERACION.md); lo de
Google Play está en [PLAY_STORE.md](PLAY_STORE.md).

## Lo que ya está en el repositorio

- **Íconos y pantalla de inicio** (`ios/Runner/Assets.xcassets`): el ícono de
  Pier, el mismo de Android y de la ficha de Play, en todos los tamaños y el de
  1024 sin transparencia (Apple lo rechaza con alfa). La pantalla de inicio
  lleva la marca sobre el verde olivo.
- **`ios/Runner/Info.plist`**: los textos de permiso de cámara, galería y
  ubicación mientras se usa la app ([PERMISOS.md](PERMISOS.md), sección iOS);
  `ITSAppUsesNonExemptEncryption` en `false` (solo HTTPS); el cliente web de
  Google (`GIDServerClientID`, el mismo que Android) y el único lugar donde
  pegar el cliente de iOS cuando exista (paso 3); el esquema de regreso de
  Stripe (`pierreposteria://safepay`) para cuando el banco autentica un pago
  fuera de la app.
- **Proyecto solo iPhone**, iOS 13.0 como mínimo (lo que piden los plugins) y
  `ios/Podfile` estándar de Flutter con esa versión; la ubicación compila sin
  el permiso «siempre».
- **Manifiesto de privacidad** (`ios/Runner/PrivacyInfo.xcprivacy`): los datos
  que recoge la app, sin rastreo. Los plugins traen el suyo.
- **`ios.yml`**, en una Mac de GitHub (`macos-26`, Xcode 26, el que Apple exige
  desde el 28 de abril de 2026), con la misma versión de Flutter que los demás
  flujos y CocoaPods (sin Swift Package Manager, que Flutter 3.44 enciende por
  omisión y chocaba con el Podfile):
  1. *Simulador de iPhone (capturas y video)*: solo a mano. Compila la app
     en debug, la instala y la abre en un simulador de iPhone, recorre el
     Inicio, el catálogo y el detalle de un producto sin iniciar sesión
     (`integration_test/capturas_ios_test.dart`, con el servidor real, solo
     lectura) y deja las tres capturas y un video en Artifacts.
  2. *Dispositivo sin firmar (release)*: a mano y con cada tag `v*`.
     Comprueba que todo compila y que el paquete cumple (solo iPhone,
     permisos, cifrado, manifiesto), guarda el `.ipa` sin firmar en
     Artifacts y dice si ya están los secretos de App Store Connect.
  3. *Firmar y subir a TestFlight*: escrito pero apagado hasta que existan
     los secretos. Solo con un tag, solo si el 2 pasó, solo si existen los
     secretos y con la aprobación de `produccion`. Firma con la llave de API
     (sin contraseñas de Apple), pone un número de compilación mayor que el
     último de Apple y sube el `.ipa`.
- **Botón de Google en iPhone**: mientras no esté el cliente de iOS (paso 3),
  «Continuar con Google» muestra un aviso y la app sigue abierta; sin eso, el
  SDK de Google la cerraría.
- Un solo esquema en Xcode, `prod`, que apunta a producción: `pubspec.yaml`
  trae `default-flavor: prod` y Flutter lo aplica también en iOS, así que
  `flutter build ios` compila ese esquema (configuraciones `Debug-prod`,
  `Release-prod` y `Profile-prod`). No hay `dev` ni `staging` en iOS.

## Compilar en GitHub sin cuenta de Apple

1. Actions → **iOS y TestFlight** → *Run workflow* → rama `main` → *Run
   workflow*. Corren *Simulador de iPhone* y *Dispositivo sin firmar* a la
   vez; tardan de 15 a 25 minutos cada uno (la Mac de GitHub cuesta diez
   veces más por minuto que Linux: no correrlo sin motivo). El trabajo de
   TestFlight sale «skipped» porque no es un tag.
2. En la página de la corrida, abajo, en **Artifacts**:
   - `capturas-simulador-iphone`: `01_inicio.png`, `02_catalogo.png`,
     `03_detalle.png`, `recorrido.mp4` (el video de todo el recorrido) y
     `capturas_ios.json` (el reporte; si el recorrido falló, el detalle).
     Duran 30 días.
   - `ipa-sin-firmar`: `pier-reposteria-sin-firma.ipa` (no se instala en
     ningún iPhone; sirve para revisar el paquete y su tamaño) y el
     `Podfile.lock` que resolvió CocoaPods. Duran 14 días.
3. El *Summary* de cada trabajo dice el simulador que se usó, qué cumple el
   paquete y si ya están los secretos de App Store Connect.

Las capturas del simulador no sirven para la ficha de la App Store (Apple
pide las medidas de un iPhone de 6.9"), pero sí para ver la app en iPhone
mientras no hay uno.

## Fechas

| Paso | Cuánto tarda, por lo general |
|---|---|
| Inscripción personal en Apple Developer | 24 a 48 h después del pago; hasta una semana si Apple pide verificar la identidad |
| Inscripción de organización | D-U-N-S 5 días hábiles (gratis, por el formulario de Apple) y después la verificación de Apple, 1 a 2 semanas: unas 2 a 4 semanas en total |
| Procesamiento de cada subida a TestFlight | 10 a 30 minutos |
| Probadores internos | Al momento, sin revisión |
| Probadores externos (Beta App Review, una vez por versión) | 1 a 2 días |
| Revisión para la App Store | 1 a 3 días en la mayoría de los casos |

## Pasos que nos tocan, en orden

### 1. Inscribirse en Apple Developer (US$99 al año)

Se hace en https://developer.apple.com/programs/enroll/ (o desde la app
«Apple Developer» en un iPhone, que es la vía más rápida porque verifica la
identidad con una foto de la identificación). Hace falta un Apple ID con
verificación en dos pasos y una tarjeta; la cuota se renueva cada año y, si
vence, la app desaparece de la App Store.

| | Cuenta personal (individual) | Cuenta de organización |
|---|---|---|
| Quién aparece como vendedor en la App Store | El nombre de la persona | «Pier Repostería» (la razón social) |
| Requisitos | Apple ID, identificación oficial, tarjeta | Entidad legal registrada, **número D-U-N-S** (gratis; Apple lo pide por su formulario), sitio web del negocio y que quien se inscribe tenga autoridad legal para firmar por la empresa |
| Cuánto tarda | 1 a 2 días (hasta una semana) | 2 a 4 semanas (D-U-N-S más la llamada de verificación de Apple) |
| Más usuarios en App Store Connect | Sí (para TestFlight y para subir builds) | Sí |
| Cambiar de personal a organización después | Se puede pedir a Apple, pero tarda y el vendedor cambia | — |

Recomendación: si lo que urge es probar en TestFlight, la personal; si la app
se va a publicar a nombre de Pier, la de organización desde el principio.
Quién: el dueño de la cuenta (no se crea ninguna desde el chat ni se paga nada
desde aquí).

### 2. El identificador `mx.com.pierreposteria` y la app en App Store Connect

1. https://developer.apple.com/account → *Certificates, Identifiers & Profiles*
   → *Identifiers* → `+` → *App IDs* → *App*. Description «Pier Repostería»,
   Bundle ID **Explicit** `mx.com.pierreposteria` (el mismo `applicationId` de
   Android y el `PRODUCT_BUNDLE_IDENTIFIER` del proyecto). Capabilities: por
   ahora ninguna; *Sign in with Apple* se activa en el paso 6.
2. https://appstoreconnect.apple.com → *My Apps* → `+` → *New App*. Platforms
   **iOS**, Name «Pier Repostería» (debe ser único en la App Store; si está
   tomado, «Pier Repostería MX»), Primary Language *Spanish (Mexico)*, Bundle ID
   el de arriba, SKU `pier-reposteria`, User Access *Full Access*.
3. Anotar el **Team ID** (arriba a la derecha en developer.apple.com/account):
   lo pide, opcional, el cliente de Google del paso 3.

El pipeline busca la app por su bundle ID: si no existe, el trabajo
*Firmar y subir a TestFlight* se detiene y lo dice.

### 3. El cliente OAuth de iOS en Google Cloud y dónde pegarlo

1. https://console.cloud.google.com → el **mismo proyecto** donde viven el
   cliente web y el de Android (el del ID `672239033567`) → *APIs y servicios*
   → *Credenciales* → *Crear credenciales* → *ID de cliente de OAuth* → Tipo
   **iOS**. Nombre «Pier Repostería iOS», ID del paquete
   `mx.com.pierreposteria`; App Store ID y Team ID son opcionales.
2. Google muestra dos valores: el **ID de cliente**
   (`NNNN-xxxx.apps.googleusercontent.com`) y el **esquema de URL de iOS**
   (`com.googleusercontent.apps.NNNN-xxxx`, el ID invertido).
3. Pegarlos en el único lugar que los espera: el bloque «Inicio con Google en
   iPhone» de `ios/Runner/Info.plist`. Ahí hay dos marcas, **PEGAR 1 de 2**
   (`GIDClientID`) y **PEGAR 2 de 2** (el esquema en `CFBundleURLTypes`): se
   sustituyen los valores de ejemplo y se quitan las marcas de comentario
   (`<!--` y `-->`) que los envuelven. La prueba
   `test/unitarias/ios/testflight_test.dart` revisa que el esquema corresponda
   al ID.
4. Subir el cambio y sacar un build nuevo. Nada cambia en el backend: el
   `idToken` sigue llevando como audiencia el cliente web (`GIDServerClientID`),
   que es contra el que el backend lo verifica, igual que en Android.

Mientras no esté pegado, el botón de Google en iPhone avisa «El inicio con
Google en iPhone todavía no está disponible» y los probadores entran con correo
y contraseña. Quién: quien tenga acceso al proyecto de Google Cloud.

### 4. La llave de API de App Store Connect y los secretos en GitHub

Esto lo hacemos nosotros, en los sitios de Apple y GitHub; ningún valor pasa
por el chat ni por el repositorio.

1. https://appstoreconnect.apple.com → *Users and Access* → *Integrations* →
   *App Store Connect API* → *Team Keys* → *Generate API Key*. Name
   «GitHub Actions», Access **App Manager** (basta para subir builds y para
   crear el certificado y el perfil; si el pipeline respondiera 403 al pedir
   los archivos de firma, cambiarla a *Admin*). Descargar el archivo
   `AuthKey_XXXXXXXXXX.p8` **en ese momento**: Apple solo lo entrega una vez.
   Anotar el **Issuer ID** (arriba de la lista) y el **Key ID** de la llave.
2. Generar la llave privada del certificado de distribución, en la laptop
   (Git Bash trae `openssl`):

   ```bash
   openssl genrsa -out pier-ios-certificado.key 2048
   ```

   Guardarla junto con la llave de Android, fuera del repositorio. Con ella el
   pipeline crea el certificado «Apple Distribution» la primera vez y lo vuelve
   a usar en cada subida. Si se pierde: revocar el certificado en
   *Certificates, Identifiers & Profiles*, generar otra llave y actualizar el
   secreto; el siguiente tag crea un certificado nuevo.
3. Cargar los cuatro secretos en el repositorio (`Settings` → *Secrets and
   variables* → *Actions* → *New repository secret*, con la cuenta dueña del
   repositorio). Van como secretos del repositorio, no del Environment: el
   trabajo que compila revisa que existan.

   | Secreto | Valor |
   |---|---|
   | `APP_STORE_CONNECT_ISSUER_ID` | El Issuer ID |
   | `APP_STORE_CONNECT_KEY_IDENTIFIER` | El Key ID |
   | `APP_STORE_CONNECT_PRIVATE_KEY` | El contenido completo del `.p8`, con sus renglones `-----BEGIN PRIVATE KEY-----` y `-----END PRIVATE KEY-----` |
   | `CERTIFICATE_PRIVATE_KEY` | El contenido completo de `pier-ios-certificado.key` |

   Desde la terminal, sin pegar nada en pantalla:
   `gh secret set APP_STORE_CONNECT_PRIVATE_KEY -R Ennimex/pier-reposteria-app < AuthKey_XXXXXXXXXX.p8`.
4. `SENTRY_DSN` y `SENTRY_AUTH_TOKEN` ya existen (los usa `release.yml`); sin
   ellos el build de iPhone sale sin Sentry y lo avisa.

Comprobación: correr a mano *iOS y TestFlight* (Actions → Run workflow). El
Summary del trabajo *Compilar para iOS* debe decir «Secretos de App Store
Connect: listos».

### 5. Sacar la versión con un tag e invitar a los probadores

1. Subir la versión en `pubspec.yaml` y `lib/config/app_version.dart`, mezclar
   a `main` y crear el tag `vX.Y.Z` ([LIBERACION.md](LIBERACION.md)). El tag
   dispara *Publicar versión* (Android) e *iOS y TestFlight*; cada uno pide su
   aprobación en `produccion`.
2. *Firmar y subir a TestFlight* calcula el número de compilación: el mayor que
   haya en TestFlight o en la App Store más uno, nunca menor que el `+BUILD`
   del pubspec. Así cada subida lleva un número mayor que la anterior, que es
   lo que Apple exige. Al terminar, el Summary enlaza al build en App Store
   Connect; Apple tarda unos minutos en procesarlo.
3. **Probadores internos** (hasta 100, sin revisión de Apple): en App Store
   Connect, *Users and Access* → `+` para dar de alta a cada persona con su
   Apple ID (rol *Developer* o *Marketing* basta) y en *TestFlight* → *Internal
   Testing* → `+` crear el grupo «Equipo Pier» con la distribución automática
   encendida. Reciben un correo; instalan la app **TestFlight** de la App
   Store y desde ahí Pier. Cada build nuevo les llega solo.
4. **Probadores externos** (hasta 10,000): *TestFlight* → *External Testing* →
   `+` grupo «Clientes»; se agregan por correo o con el enlace público del
   grupo. El primer build de cada versión pasa por **Beta App Review** (1 a 2
   días): hay que llenar *Test Information* (qué probar, correo de contacto,
   URL del aviso de privacidad) y *Sign-In Required* con la cuenta solo para
   revisores de [PLAY_STORE.md](PLAY_STORE.md) y la nota de que el pago está en
   modo de prueba de Stripe (tarjeta 4242 4242 4242 4242).
5. Cada build de TestFlight caduca a los 90 días; la Release de GitHub guarda
   el `.ipa` y los símbolos el mismo tiempo.

### 6. Lo que falta para la App Store (después de TestFlight)

| Requisito | Guía de Apple | Estado | Quién |
|---|---|---|---|
| **Inicio de sesión con Apple** | 4.8: una app que ofrece un inicio de sesión de terceros (Google) debe ofrecer también *Sign in with Apple* o uno equivalente que no comparta datos con terceros | Falta. App: activar la capability en el App ID (paso 2), agregar el paquete `sign_in_with_apple` y el botón junto al de Google. Backend: un endpoint que verifique el *identity token* de Apple (como `POST /auth/google-mobile` con el de Google) y cree o abra la cuenta; va a `NOTA_PARA_PEDRO.md` | App: nosotros. Backend: Pedro |
| **Borrar la cuenta desde la app** | 5.1.1(v): si la app permite crear una cuenta, debe permitir borrarla desde dentro | **Ya está** desde #222: Más → Mis datos → «Eliminar mi cuenta» (`DELETE /usuarios/perfil`), sin pedirlo por correo. Falta probarlo en un iPhone desde TestFlight | Nosotros |
| **Cuestionario de privacidad** (*App Privacy*) | 5.1.1 | Falta llenarlo en App Store Connect. Base: `ios/Runner/PrivacyInfo.xcprivacy` (nombre, correo, teléfono, dirección y ubicación precisa, historial de compras, fotos, reseñas, mensajes de soporte, búsquedas y clics, fallos y rendimiento; nada se usa para rastreo) y la tabla de [PLAY_STORE.md](PLAY_STORE.md) | Usuario, con esa lista |
| **Capturas de iPhone** | 2.3.3 | Faltan. Obligatorias las de iPhone de 6.9" (1320 × 2868 o 1290 × 2796 px); las de iPad no, porque la app es solo iPhone. Sin Mac se toman en un iPhone con el build de TestFlight (iPhone 16 Pro Max o 15 Pro Max dan esa medida) | Probador con iPhone; el usuario elige |
| URL del aviso de privacidad y de soporte | 5.1.1, 1.5 | Las de [PLAY_STORE.md](PLAY_STORE.md): `https://pier-reposteria.vercel.app/legales?tab=privacy` y el sitio | Usuario las captura |
| Clasificación por edad, categoría y descripción | — | Faltan: cuestionario de edad (tienda de comida, sin contenido sensible), categoría *Food & Drink*, descripción y palabras clave | Usuario (borrador: nosotros) |
| Cuenta para los revisores y notas | 2.1 | La misma cuenta solo para revisores del paso 5 y la nota del pago de prueba | Usuario o Pedro |
| Cifrado de exportación | — | Resuelto: `ITSAppUsesNonExemptEncryption` en `false` | — |
| Xcode 26 | Obligatorio desde el 28 de abril de 2026 | Resuelto: `macos-26` | — |

## Si algo falla

- **«La app mx.com.pierreposteria no existe en App Store Connect»**: paso 2.
- **403 al pedir los archivos de firma**: la llave de API no tiene permiso
  para certificados; subirla a *Admin* (paso 4) o revisar que los cuatro
  secretos sean de la misma cuenta.
- **ITMS-90683, falta un texto de permiso**: Info.plist perdió una llave
  `NS...UsageDescription` ([PERMISOS.md](PERMISOS.md)).
- **«Invalid Bundle Version» o número repetido**: el cálculo del paso 5 toma el
  mayor de TestFlight y de la App Store; si Apple todavía procesa una subida,
  esperar a que termine y relanzar el tag con `--failed`.
- **En el iPhone, «Continuar con Google» avisa que no está disponible**: paso 3.
- **Xcode menor que 26**: el runner ya no es `macos-26`; revisar `ios.yml`.
