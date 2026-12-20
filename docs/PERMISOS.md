# Permisos de Android y de iOS

Qué permisos declara la app, para qué los usa y cuándo los pide (#227). La
regla: pedir solo lo que aporta algo, en el momento en que se usa y después de
explicar para qué. Sin el permiso, la app sigue funcionando.

## Permisos del APK de release

| Permiso | Tipo | Para qué | Cuándo se pide | Sin él |
|---|---|---|---|---|
| `INTERNET` | Normal (no se pide) | Hablar con el API, Stripe, Google y Sentry | Nunca: Android lo da al instalar | — |
| `ACCESS_NETWORK_STATE` | Normal (no se pide) | Saber si hay red (lo declaran los plugins) | Nunca | — |
| `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` | **Peligroso: en tiempo de ejecución** | Llenar la dirección de entrega con la que el teléfono ve en ese punto y guardar el punto exacto, para que el repartidor llegue sin perderse | Solo al tocar «Usar mi ubicación actual» en la hoja de dirección, después de la explicación | La dirección se guarda igual, escrita a mano |

`AndroidManifest.xml` explica la ubicación en un comentario junto a los
permisos. Para ver la lista real de un APK:

```sh
aapt dump permissions pier-reposteria-vX.Y.Z.apk
```

## Lo que la app no pide

- **Cámara (`CAMERA`):** las fotos de un reembolso, la de una entrega y la de
  perfil (#345) se toman con la app de cámara del teléfono (`image_picker`),
  que no necesita
  el permiso. Igual, antes de abrirla la app explica para qué es la foto y el
  cliente puede decir «Ahora no».
- **Notificaciones (`POST_NOTIFICATIONS`):** la app no manda notificaciones
  push; las del cliente y del personal se consultan dentro de la app.
- **Ubicación en segundo plano:** nunca se lee la ubicación con la app
  cerrada ni fuera del formulario de dirección.

## Cómo se pide la ubicación

1. El cliente toca «Usar mi ubicación actual», arriba de la hoja «Nueva
   dirección»; escribirla a mano queda abajo, como segunda opción.
2. La app muestra «Usar tu ubicación» con el motivo y dos opciones: «Ahora no»
   (no se pide nada) y «Continuar».
3. Con «Continuar», Android muestra su diálogo de permiso. Primero el permiso
   y después la posición: si la ubicación del teléfono está apagada, al leerla
   Android muestra el diálogo de Google para encenderla sin salir de la app.
4. Según la respuesta:
   - **Lo da:** se lee la posición una vez y el geocodificador del teléfono
     (paquete `geocoding`: Google en Android, Apple en iOS; necesita internet)
     dice qué dirección hay en ese punto. La hoja la propone en la tarjeta
     «¿Entregamos aquí?»: calle y número, colonia y si tiene envío, alias de
     un toque (Casa ya marcada, Trabajo u Otro) y referencias para el
     repartidor. Si todo salió, se guarda con un toque. Si falta algo, pide
     solo eso: el número (el backend exige un dígito) o la colonia, si no
     coincide con la lista de envío (normalizada como en el backend). Si la
     colonia no tiene envío, lo dice y ofrece recoger en sucursal.
     «Corregir» abre el formulario ya lleno. Nunca se borra lo que el cliente
     ya escribió: solo se llenan los campos vacíos. Las coordenadas van
     siempre (`lat` y `lng` en `POST /direcciones`).
   - **Sin geocodificador o sin internet:** queda el formulario normal y la
     dirección se guarda igual con sus coordenadas.
   - **Lo niega:** la dirección se guarda sin coordenadas.
   - **Lo niega para siempre:** la app lo dice y ofrece «Abrir Ajustes».
   - **Concede solo la aproximada (Android 12+):** el permiso queda dado,
     pero la posición trae kilómetros de error y la app no tiene mapa para
     corregir el punto, así que no se guarda: la app avisa, pide escribir
     la dirección o dar la precisa, y ofrece «Abrir Ajustes».
   - **La ubicación sigue apagada** (el cliente rechazó el diálogo de Google
     o el teléfono no lo tiene): la app pide activarla y ofrece «Activar
     ubicación», que abre los ajustes de ubicación del teléfono.
5. Si falla la lectura de la ubicación o de la dirección, a Sentry va solo la
   etapa y el tipo de error (`MonitorDeUbicacion`, en
   `lib/config/monitoreo.dart`), nunca las coordenadas ni la dirección.

Código: `lib/data/services/ubicacion_service.dart`,
`lib/data/services/geocodificador_service.dart`,
`lib/ui/core/ui/explicacion_permiso.dart` y
`lib/ui/checkout/widgets/direccion_form_sheet.dart`.

## Política de ubicación precisa de Google Play (desde el 27-ene-2027)

Google Play actualiza su política de permisos de ubicación el **27 de enero
de 2027**: las apps con `ACCESS_FINE_LOCATION` tienen que presentar en Play
Console una **declaración de ubicación precisa** que diga qué función la
usa y por qué no bastan la ubicación aproximada ni el *botón de ubicación*
del sistema (una lectura precisa por toque, sin el diálogo de permiso;
Google lo exige para los usos de una sola vez en las apps que apuntan a
Android 17, API 37). Las apps que no cumplan pueden ver rechazadas sus
actualizaciones.

- **Lo que declara Pier:** la única función es «Usar mi ubicación actual» al
  agregar una dirección de entrega (#227), como se describe arriba: la
  ubicación precisa llena la dirección de entrega y guarda su punto exacto.
  Desde el 19-dic-2026 también la llena, así que el texto de la declaración
  debe decirlo. La aproximada no
  sirve porque el repartidor necesita el punto exacto y la app no tiene mapa
  para corregirlo; el botón de ubicación todavía no aplica porque la app
  apunta a Android 16 (`targetSdk` 36). El texto de la declaración, en
  español y en inglés, está fuera del repositorio
  (`pendientes_issues/2026-12-14_declaracion_ubicacion_precisa_play.md`) y
  se captura en Play Console, no se envía desde aquí.
- **Plan:** cuando la app apunte a Android 17 (API 37), «Usar mi ubicación»
  pasa al botón de ubicación del sistema (una lectura precisa por toque) y
  `ACCESS_FINE_LOCATION` queda declarado solo para ese botón, con
  `android:usesPermissionFlags="onlyForLocationButton"`; es la vía que
  Google exige para usos de una sola vez como este (su ejemplo: autocompletar
  una dirección de entrega). La app no necesita la ubicación de forma
  continua: la lee una vez por toque y el cliente puede elegir «Solo esta
  vez» en el diálogo del sistema.
- **Si Play pide un video:** debe mostrar la hoja de dirección, el toque en
  «Usar mi ubicación actual», la explicación «Usar tu ubicación» con «Ahora
  no» y «Continuar», el diálogo de permiso de Android, la tarjeta
  «¿Entregamos aquí?» con la dirección llenada y guardada con un toque y,
  después, la misma hoja guardando una dirección escrita a mano sin el
  permiso.

## iOS

En iPhone no hay manifiesto: cada permiso se declara con un texto en
`ios/Runner/Info.plist` que iOS muestra en su diálogo, y el diálogo aparece la
primera vez que la app usa cada cosa. Sin el texto, App Store Connect rechaza
la subida. Los mismos momentos y las mismas explicaciones previas que en
Android (`docs/APP_STORE.md`).

| Llave | Para qué | Cuándo se pide |
|---|---|---|
| `NSCameraUsageDescription` | Tomar la foto de perfil, la de una comanda o la evidencia de un reembolso o de una entrega | Al elegir «Tomar foto», después de la explicación |
| `NSPhotoLibraryUsageDescription` | Elegir esas fotos de la galería | Al elegir «De la galería»; en iOS 14+ el selector del sistema no pide permiso, pero la política de Apple exige el texto |
| `NSMicrophoneUsageDescription` | Nada: la app no graba audio ni video. El selector de fotos (`image_picker`) referencia la API de grabación y Apple exige el texto aunque no se use | Nunca |
| `NSLocationWhenInUseUsageDescription` | Llenar una dirección de entrega y guardar su punto exacto, solo mientras se usa la app | Solo al tocar «Usar mi ubicación actual» |

Lo que no pide en iOS: ubicación «siempre» (en `ios/Podfile`,
`geolocator_apple` se compila con `BYPASS_PERMISSION_LOCATION_ALWAYS=1`, así
que ni siquiera puede pedirla) ni notificaciones. El manifiesto de privacidad
(`ios/Runner/PrivacyInfo.xcprivacy`) declara los datos que la app recoge, sin
rastreo.
