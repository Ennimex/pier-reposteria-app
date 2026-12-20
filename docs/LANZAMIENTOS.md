# Lanzamientos

Cuándo sale una versión de la app. Cómo se publica está en
[LIBERACION.md](LIBERACION.md) y lo que trae cada una, en
[NOTAS_VERSION.md](NOTAS_VERSION.md).

## Un tren por sprint

- Sale una versión al cierre de cada sprint. El tren es el milestone del
  sprint: lo que esté cerrado al corte sale en esa versión y lo abierto pasa
  al siguiente sprint.
- Durante el sprint, los arreglos entran a `main` con la suite y el
  analizador en verde, sin subir la versión, sin ensayos, sin tags y sin
  Play.

## Congelar y probar

- Dos o tres días antes del cierre se congela: desde ese momento solo entran
  arreglos.
- Al congelar se sube la versión (`pubspec.yaml` y
  `lib/config/app_version.dart`), se corre el ensayo de «Publicar versión» y
  se prueba en un celular real.

## Publicar

1. Con «crea el tag», el AAB de la Release va primero a la **prueba interna**
   de Play, solo para Pedro y Tilin.
2. Con el visto bueno de Pedro y Tilin, los dos, se promueve ese mismo AAB a
   producción, sin volver a subirlo.
3. Si aparece un error en la prueba interna, se arregla y sale como la
   siguiente versión de parche. La candidata no llega al público.

## Fuera del tren

Un hotfix sale sin esperar el cierre solo si la app se cierra, no deja
entrar, muestra precios mal, expone datos o llega un aviso de Google.

## Backend compatible

El backend solo cambia de forma compatible: puede agregar campos, pero no
quitar ni renombrar los que leen versiones de la app ya publicadas.

## Número de versión (SemVer)

- Una función nueva sube el número de en medio (2.6.4 → 2.7.0).
- Si solo hay arreglos, sube el último (2.7.0 → 2.7.1).
- El número de compilación (`+N`) sube en cada versión que se envía a Play.
