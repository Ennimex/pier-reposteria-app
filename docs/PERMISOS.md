# Permisos de Android y de iOS

Qué permisos declara la app, para qué los usa y cuándo los pide (#227). La
regla: pedir solo lo que aporta algo, en el momento en que se usa y después de
explicar para qué. Sin el permiso, la app sigue funcionando.

## Permisos del APK de release

| Permiso | Tipo | Para qué | Cuándo se pide | Sin él |
|---|---|---|---|---|
| `INTERNET` | Normal (no se pide) | Hablar con el API, Stripe, Google y Sentry | Nunca: Android lo da al instalar | — |
| `ACCESS_NETWORK_STATE` | Normal (no se pide) | Saber si hay red (lo declaran los plugins) | Nunca | — |
| `ACCESS_FINE_LOCATION` y `ACCESS_COARSE_LOCATION` | **Peligroso: en tiempo de ejecución** | Guardar el punto exacto de una dirección de entrega, para que el repartidor llegue sin perderse | Solo al tocar «Usar mi ubicación» en el formulario de dirección, después de la explicación | La dirección se guarda igual, escrita a mano |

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

1. El cliente toca «Usar mi ubicación».
2. La app muestra «Usar tu ubicación» con el motivo y dos opciones: «Ahora no»
   (no se pide nada) y «Continuar».
3. Con «Continuar», Android muestra su diálogo de permiso.
4. Según la respuesta:
   - **Lo da:** se lee la posición una vez y la dirección se guarda con sus
     coordenadas (`lat` y `lng` en `POST /direcciones`).
   - **Lo niega:** la dirección se guarda sin coordenadas.
   - **Lo niega para siempre:** la app lo dice y ofrece «Abrir Ajustes».
   - **La ubicación del teléfono está apagada:** la app pide activarla.

Código: `lib/data/services/ubicacion_service.dart`,
`lib/ui/core/ui/explicacion_permiso.dart` y
`lib/ui/checkout/widgets/direccion_form_sheet.dart`.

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
| `NSLocationWhenInUseUsageDescription` | El punto exacto de una dirección de entrega, solo mientras se usa la app | Solo al tocar «Usar mi ubicación» |

Lo que no pide en iOS: ubicación «siempre» (en `ios/Podfile`,
`geolocator_apple` se compila con `BYPASS_PERMISSION_LOCATION_ALWAYS=1`, así
que ni siquiera puede pedirla) ni notificaciones. El manifiesto de privacidad
(`ios/Runner/PrivacyInfo.xcprivacy`) declara los datos que la app recoge, sin
rastreo.
