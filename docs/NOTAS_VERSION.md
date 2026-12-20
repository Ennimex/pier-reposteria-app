# Notas de versión

Lo que cambia para la gente en cada versión, escrito a mano, y el texto que se
pega en «Novedades de esta versión» de Play Console (es-419, máximo 500
caracteres). Las notas de la Release de GitHub salen aparte, de los commits
desde el tag anterior (`tool/resumen/release.dart`; ver
[LIBERACION.md](LIBERACION.md)).

## 2.7.0 (16)

La versión del Sprint 6 («Producción y accesibilidad»). La 2.6.4 (15) no
salió: la versión se subió en `main` (5b9eeca, 15 de diciembre de 2026), pero
nunca tuvo tag ni Release y no llegó a Play. Por eso la 2.7.0 trae todo lo que
cambió desde la v2.6.3 (14), la de producción. #405 y #406, cerrados en el
Sprint 6, ya salieron en la 2.6.3 y no se repiten aquí.

### Nuevo

- **«Usar mi ubicación actual» llena la dirección de entrega (#227).** En la
  hoja «Nueva dirección» del pago, el botón va arriba y escribirla a mano
  queda abajo, como segunda opción. Primero el permiso y después la posición:
  con la ubicación del teléfono apagada, Android muestra el diálogo de Google
  para encenderla y, si se rechaza, la hoja ofrece «Activar ubicación». Con la
  posición, el geocodificador del teléfono (paquete `geocoding`) lee la
  dirección y la tarjeta «¿Entregamos aquí?» la propone: calle y número,
  colonia, ciudad, el costo del envío, el alias de un toque (Casa, Trabajo u
  Otro) y las referencias para el repartidor. Si todo salió, se guarda con un
  toque; si falta el número o la colonia no está en la lista de envío, pide
  solo eso, y «Corregir» abre el formulario ya lleno sin borrar lo que el
  cliente escribió.
  - **Sin envío:** si la dirección está en otra ciudad, aunque su colonia se
    llame como una con envío (el «Centro» de Pachuca no es el de Huejutla), o
    si el cliente dice que su colonia no está en la lista, la tarjeta avisa
    que no hay envío a domicilio y ofrece «Recoger en sucursal». La ciudad con
    envío es la de la dirección general que Dirección captura en el panel
    (`contacto.direccion.ciudad`); sin red, la del último contacto guardado y,
    si nunca llegó, la de `BusinessInfo`. Se compara, sin acentos ni
    mayúsculas, con el municipio o con la localidad que más se repite entre
    los lugares que devuelve el teléfono (Google a veces pone la colonia como
    localidad en uno); si el teléfono no da la ciudad, la tarjeta pide
    confirmar la colonia en la lista.
  - «Calle Ninguno» (así marca Google en México una calle sin nombre),
    «Unnamed Road» y «Calle sin nombre» no cuentan como calle.
  - Sin geocodificador o sin internet queda el formulario normal y la
    dirección se guarda igual con el punto para el repartidor. Si algo falla,
    a Sentry va solo la etapa y el tipo de error, nunca las coordenadas ni la
    dirección.
  - En producción la hoja se abre desde el pago, que sigue cerrado mientras
    el backend tenga las llaves de prueba de Stripe (ver la 2.6.2).
- **Reportar y bloquear (#407)**, lo que iba a salir en la 2.6.4. Google Play
  lo pide para el contenido que publican los usuarios. El backend no cambia:
  la app usa las rutas de reportes que ya tenía
  (`reportesContenidoRoutes.js`).
  - **Reportar** en las reseñas de otros clientes (detalle del producto y
    «Opiniones») y en los comentarios de Novedades (la tarjeta y la hoja de
    comentarios): una hoja con los cinco motivos del backend (contenido
    ofensivo, spam o publicidad, datos personales, fuera de tema, otro) y un
    detalle opcional de hasta 500 caracteres. Va a `POST /resenas/:id/reportes`
    o `POST /publicaciones/comentarios/:id/reportes` y el personal lo atiende
    en el panel web (Atención a clientes, Reportes). Al enviarlo dice
    «Gracias, el equipo lo revisará.»; si ya lo había reportado, lo dice; si
    falla (muchos reportes seguidos, ya no publicado, sin conexión), el aviso
    queda en la hoja para intentarlo de nuevo. Sin sesión, un diálogo pide
    iniciarla. Ya no se abre la app de correo: se quitó lo que armaba el
    correo de #328.
  - **Bloquear a este usuario**, junto a «Reportar» en las reseñas de otros
    clientes, con confirmación: sus reseñas dejan de verse en el detalle y en
    «Opiniones» (también en su resumen de estrellas). Se guarda solo en el
    celular y por cuenta: lo que bloquea una cuenta no le oculta nada a otra
    en el mismo celular. Solo con sesión.
  - **Usuarios bloqueados** en Mi Perfil, bajo «Editar perfil», para
    desbloquear.
  - «Opiniones» ya no pide `/resenas/mis-resenas` para saber cuáles son del
    cliente: cada reseña trae `usuario_id`.
  - Queda para después (#408): bloquear en los comentarios de Novedades y en
    las reseñas destacadas del Inicio, que no traen el id del autor.
- **Atrás dos veces para salir, en Android (#412).** En la raíz de cada rol
  (cliente, personal y repartidor), atrás regresa a la primera pestaña. Ahí,
  el primer atrás muestra «Presiona atrás otra vez para salir» y el segundo,
  en menos de 2 s, sale. Los diálogos y las pantallas internas se cierran
  antes, como siempre.

### Accesibilidad

- **Contraste (#400).** Todo texto da 4.5:1 (3:1 el grande) con las 11
  paletas, oscureciendo el texto y sin tocar los colores de temporada. Se
  revisaron el catálogo, Inicio, Nosotros, Más, Mis Quejas, el detalle, el
  carrito, el pago, los pedidos, favoritos, reseñas, el acceso,
  notificaciones, Mi Perfil, reembolsos y opiniones, y las pantallas del
  personal y del repartidor. La terracota de error, el rojo de las insignias
  y el azul de «En camino» se oscurecieron lo justo para volver al texto
  blanco. Los avisos con color propio ya piden el texto que les toca.
- **Letra al 200 % (#402, #403).** El carrusel del Inicio crece con la letra
  en vez de cortar el texto, la ayuda del buscador cabe en un renglón y «Ver
  Menú» de Favoritos se ve completo.

### Correcciones

- «Más» cuenta los mismos favoritos que muestra «Mis Favoritos»; antes contaba
  los de productos dados de baja (#410).
- Sin sesión, «Reportar» pide iniciarla con un diálogo; antes era un aviso que
  se quedaba pegado.
- Los avisos con acción deciden si se cierran solos (desde Flutter 3.38 se
  quedaban hasta tocarlos).
- Los avisos de bloquear ya no repiten el punto cuando el nombre lo trae.

### Por dentro

- El CI descarga el backend (privado desde el 15 de diciembre) con su llave de
  despliegue de solo lectura.
- `docs/LANZAMIENTOS.md`: una versión al cierre de cada sprint.
- Paquete nuevo: `geocoding` 5.1.0. `docs/PERMISOS.md` y el texto del permiso
  de ubicación de iOS dicen que la ubicación precisa también llena la
  dirección de entrega; la declaración de ubicación precisa de Play Console
  debe decir lo mismo.
- Pruebas nuevas de contraste (11 paletas), de letra grande, del botón atrás
  y de «Usar mi ubicación actual». La suite pasa de 2,886 a 3,231.

### Play Console, «Novedades de esta versión» (es-419, 480 caracteres)

No menciona pagos ni «Usar mi ubicación actual»: en producción la hoja de
dirección solo se abre desde el pago, que sigue cerrado.

```
<es-419>
Novedades de la versión 2.7.0:
• Ahora puedes reportar una reseña o un comentario eligiendo el motivo, y bloquear a un usuario para ocultar sus reseñas.
• Textos más fáciles de leer: más contraste en toda la app.
• Si usas la letra grande del celular, el Inicio y Favoritos ya no cortan el texto.
• En Android, desde otra pestaña, atrás te regresa al Inicio, y para salir se presiona atrás dos veces.
• El número de favoritos coincide con tu lista.
• Otras correcciones y mejoras.
</es-419>
```

## 2.6.3 (14)

Vuelve a funcionar **agregar al carrito**; lo único que sigue bloqueado
mientras el backend tenga las llaves de prueba de Stripe es **pagar**. Se
envía a Play cuando Google apruebe la 2.6.2 (13); la ficha no cambia.

- **Solo el pago bloqueado** (`ComprasProvider.pagoBloqueado`): el «+» del
  catálogo y de la búsqueda, «Añadir» del detalle con la hoja «¿Caliente o
  fría?», el «+» de los recomendados y de Favoritos, «Agregar» de Novedades
  y «Reordenar» del perfil vuelven a la normalidad, sin «Próximamente».
  «Proceder al Pago» sigue deshabilitado con «Próximamente», y el checkout y
  su ruta siguen cerrados con la nota. La decisión es la misma:
  `GET /pagos/config` al abrir y al volver a primer plano, solo `pk_live_`
  abre; dev y staging no bloquean nada.
- **La nota** del detalle, del carrito y del checkout ahora dice «Pronto
  podrás pagar desde la app. Mientras tanto, haz tu pedido en sucursal o
  escríbenos por WhatsApp.», con punto final (#406).
- **Favoritos:** la tarjeta ya no desborda 4 px por abajo en un celular de
  360 dp: el texto toma lo que necesita y la foto cede, como en el catálogo
  (#405), con prueba de regresión a 320, 360, 384 y 411 dp con la letra
  normal, al 130 % y al 200 %.

### Play Console, «Novedades de esta versión» (es-419, 435 caracteres)

```
<es-419>
Ya puedes armar tu carrito.
• Agrega pasteles, postres y bebidas al carrito desde el catálogo, el detalle, tus favoritos y las novedades; elige el tamaño y, en bebidas, caliente o fría.
• Vuelve a llenar el carrito con un pedido anterior desde tu perfil.
• El pago desde la app llega pronto. Mientras tanto, haz tu pedido en sucursal o escríbenos por WhatsApp desde la app.
• La tarjeta de Favoritos ya no se corta en pantallas chicas.
</es-419>
```

## 2.6.2 (13)

La primera versión para **producción** en Google Play (acceso otorgado el 14
de diciembre de 2026). Sale con las **compras bloqueadas**: el backend sigue
con las llaves de prueba de Stripe y la app publicada no debe cobrar. Trae
todo lo de la 2.6.1 y, además:

- **Bloqueo de compras en producción** (`ComprasProvider`,
  `lib/ui/core/state/compras_provider.dart`): solo en el sabor `prod`, al
  abrir la app y cada vez que regresa a primer plano, pide `GET /pagos/config`
  (público). Si la llave pública empieza con `pk_live_`, las compras se
  abren; si empieza con `pk_test_`, viene vacía o el servidor no responde,
  quedan bloqueadas. En dev y staging no se bloquea nada y las pruebas con la
  tarjeta 4242 siguen igual. Cuando Pedro ponga las llaves reales, las compras
  se abren solas, sin publicar otra versión.
- **Qué queda bloqueado** (visible, deshabilitado y con «Próximamente», que
  TalkBack lee así; desde la 2.6.3 solo el pago, ver arriba): el «+» del
  catálogo (cuadrícula y lista), «Añadir» del detalle y el «+» de sus
  recomendados, el «+» de Favoritos, «Agregar» de Novedades, «Reordenar» del
  perfil, «Proceder al Pago», el checkout y su ruta, y la hoja «¿Caliente o
  fría?» (que ya no se abre). «Avísame» de los productos agotados sigue
  funcionando.
- **Nota con WhatsApp** en el detalle de producto, en el carrito y en el
  checkout: «Pronto podrás pedir y pagar desde la app. Mientras tanto, haz tu
  pedido en sucursal o escríbenos por WhatsApp», con el botón que abre
  WhatsApp (el mismo enlace que usa Contacto). Lo que ya está en el carrito se
  conserva; solo no se puede pagar.
- La ficha de Play Store para esta etapa (sin pedidos ni pagos) está en
  [PLAY_STORE.md](PLAY_STORE.md).

### Play Console, «Novedades de esta versión» (es-419, 422 caracteres)

```
<es-419>
Pier Repostería llega a Google Play.
• Explora el menú: pasteles, postres y bebidas de cafetería con sus precios, tamaños y promociones.
• Guarda tus favoritos y compártelos con su enlace.
• Entérate de las novedades de Pier: fotos, videos y promociones.
• Consulta sucursales, horarios y contacto.
Pronto podrás pedir y pagar desde la app. Mientras tanto, haz tu pedido en sucursal o escríbenos por WhatsApp desde la app.
</es-419>
```

## 2.6.1 (12)

Primera versión que pasa por «Publicar versión» desde la v2.5.0. La 2.6.0 (11)
no tuvo tag ni Release: se compiló en la laptop el 6 de diciembre de 2026 desde
`91f6d7f` con la llave del equipo, sin Sentry, y se subió a mano a la prueba
cerrada (Alpha) de Play Console, sin pasar por «Publicar versión». Por eso la
2.6.1 trae todo lo de la 2.6.0 y, además, lo de diciembre.

### Lo que traía la 2.6.0 (desde la v2.5.0)

- Bebidas calientes o frías: el detalle, el catálogo, los favoritos y las
  novedades preguntan la temperatura; va en el carrito, el resumen y el pedido,
  y «volver a pedir» la repite (#395).
- Cambiar la foto de perfil desde «Editar perfil» (#393); las fotos funcionan
  en Android 16 (#390).
- Al recoger en sucursal, elegir la sucursal y una hora dentro de su horario
  (#320).
- Letra Poppins como la web y «Licencias de software» en «Acerca de Pier»
  (#398).
- El personal y el repartidor con el color fijo de su rol, las urgencias de las
  comandas con los colores de la web y todo el texto con contraste de 4.5:1
  (#397, #400).
- Inicio: la frase bajo el saludo cambia con la hora, la fecha y la temporada;
  la fila de categorías lleva íconos y se recorre hasta la última.
- Inicio más rápido: el arranque espera 1 s en vez de 1.8 s, las secciones de
  abajo se arman cuando el scroll las acerca y el carrusel no corre en segundo
  plano (#341, #352, #353).
- Repartidor: si no pudo avisar la llegada ofrece reintentar y el panel vuelve
  a traer los datos al regresar a la app.
- Letra grande: las tarjetas del catálogo, el botón de compra y «Ver más» caben
  en pantallas angostas (#362, #364, #369); «Ver mi reseña» se anuncia como
  botón en los lectores de pantalla (#351).

### Nuevo en la 2.6.1

- Ubicación aproximada: si el teléfono comparte solo la ubicación aproximada
  (Android 12 o más), «Usar mi ubicación» avisa, no guarda el punto y ofrece
  abrir Ajustes; la dirección se puede escribir a mano (#227 y la política de
  ubicación precisa de Play del 27 de enero de 2027, ver
  [PERMISOS.md](PERMISOS.md)).
- Preparación para iPhone: íconos, pantalla de inicio, permisos en español,
  solo iPhone con iOS 13 o más, flujo «iOS y TestFlight» en GitHub con capturas
  del simulador y `.ipa` sin firmar ([APP_STORE.md](APP_STORE.md)). En Android
  no cambia nada. «Continuar con Google» en iPhone avisa mientras no exista el
  cliente de Google de iOS.

### Play Console, «Novedades de esta versión» (es-419, 466 caracteres)

```
<es-419>
Novedades:
• Bebidas calientes o frías: elige la temperatura al pedir.
• Cambia tu foto desde Editar perfil.
• Al recoger, elige la sucursal y una hora de su horario.
• Letra nueva, colores más legibles y mejor con letra grande.
• El Inicio abre más rápido.
• Si tu teléfono comparte solo la ubicación aproximada, la app te avisa para que escribas la dirección.
Los pagos siguen en modo de prueba: tarjeta 4242 4242 4242 4242, cualquier fecha futura y cualquier CVC.
</es-419>
```
