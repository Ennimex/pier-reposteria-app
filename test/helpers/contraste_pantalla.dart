// test/helpers/contraste_pantalla.dart — mide el contraste de cada texto que
// se ve en la pantalla montada, como lo pide WCAG 2.x (#400): 4.5:1 el texto
// normal y 3:1 el grande (24 dp o más, o 18.66 dp o más en w700).
//
// El color del texto se toma de su estilo (con la opacidad de sus ancestros:
// Opacity y FadeTransition) y el fondo, de las capas de color de sus
// ancestros mezcladas (ColoredBox, DecoratedBox, Ink y Material,
// que también pinta el fondo de Scaffold, Card, los botones y los avisos).
// Un texto sobre una foto o un degradado no tiene un fondo que medir: se
// salta (ver [textosConPocoContraste]).
//
//   final malos = textosConPocoContraste(tester);
//   expect(malos, isEmpty, reason: malos.join('\n'));
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:provider/provider.dart';

/// La app con el tema de la paleta que se vea, como app.dart: el ThemeData
/// se vuelve a armar cuando TemaProvider cambia la paleta (la de la
/// temporada o la del rol en sesión), así se miden también los colores que
/// salen del tema (los botones sin color propio).
Widget appConTema(Widget home) => Builder(
  builder: (context) {
    context.watch<TemaProvider>();
    return MaterialApp(theme: AppTheme.lightTheme, home: home);
  },
);

/// Un texto que no llega al contraste que le toca.
class TextoConPocoContraste {
  const TextoConPocoContraste({
    required this.texto,
    required this.color,
    required this.fondo,
    required this.contraste,
    required this.minimo,
    required this.tamano,
  });

  final String texto;
  final Color color;
  final Color fondo;
  final double contraste;
  final double minimo;
  final double tamano;

  static String _hex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  @override
  String toString() =>
      '«$texto»: ${_hex(color)} sobre ${_hex(fondo)} = '
      '${contraste.toStringAsFixed(2)} (pide ${minimo.toStringAsFixed(1)}, '
      '${tamano.toStringAsFixed(0)} dp)';
}

/// Los textos visibles con menos contraste del que pide WCAG AA. Se saltan
/// los que están dentro de [ignorarDentroDe] (por ejemplo, el texto sobre la
/// foto del carrusel), los de un botón deshabilitado (WCAG no les pide
/// contraste), los invisibles y los que no tienen un fondo de color sólido.
List<TextoConPocoContraste> textosConPocoContraste(
  WidgetTester tester, {
  List<Finder> ignorarDentroDe = const [],
}) {
  final ignorados = <Element>{
    for (final f in ignorarDentroDe) ...f.evaluate(),
  };
  final pantalla = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  final malos = <TextoConPocoContraste>[];
  for (final elemento in find.byType(RichText).evaluate()) {
    final render = elemento.renderObject;
    if (render is! RenderBox || !render.hasSize || render.size.isEmpty) continue;
    final rect = render.localToGlobal(Offset.zero) & render.size;
    if (!rect.overlaps(pantalla)) continue;
    final capa = _capas(elemento, ignorados);
    if (capa == null) continue;
    final widget = elemento.widget as RichText;
    for (final trozo in _trozos(widget.text, const TextStyle())) {
      final color = trozo.estilo.color;
      if (color == null) continue;
      final frente = Color.alphaBlend(
        color.withValues(alpha: color.a * capa.opacidad),
        capa.fondo,
      );
      final medida = contraste(frente, capa.fondo);
      final tamano = trozo.estilo.fontSize ?? 14;
      final peso = trozo.estilo.fontWeight ?? FontWeight.w400;
      final grande = tamano >= 24 || (tamano >= 18.66 && peso.value >= 700);
      final minimo = grande ? 3.0 : contrasteMinimoTexto;
      if (medida + 0.005 < minimo) {
        malos.add(
          TextoConPocoContraste(
            texto: trozo.texto.trim(),
            color: frente,
            fondo: capa.fondo,
            contraste: medida,
            minimo: minimo,
            tamano: tamano,
          ),
        );
      }
    }
  }
  return malos;
}

/// Un pedazo de texto con su estilo ya combinado con el de sus padres.
typedef _Trozo = ({String texto, TextStyle estilo});

Iterable<_Trozo> _trozos(InlineSpan span, TextStyle padre) sync* {
  if (span is! TextSpan) return;
  final estilo = padre.merge(span.style);
  final texto = span.text ?? '';
  if (texto.trim().isNotEmpty) yield (texto: texto, estilo: estilo);
  for (final hijo in span.children ?? const <InlineSpan>[]) {
    yield* _trozos(hijo, estilo);
  }
}

/// El fondo sólido detrás de [elemento] y la opacidad que le dan sus
/// ancestros; null si se salta (ignorado, invisible, deshabilitado o sobre
/// una foto o un degradado).
({Color fondo, double opacidad})? _capas(
  Element elemento,
  Set<Element> ignorados,
) {
  final colores = <Color>[];
  var opacidad = 1.0;
  var saltar = false;
  var opaco = false;
  void agregar(Color? color) {
    if (color == null || color.a == 0 || opaco) return;
    colores.add(color);
    if (color.a >= 1) opaco = true;
  }

  void decoracion(Decoration? d) {
    if (d is! BoxDecoration) return;
    if (d.gradient != null || d.image != null) {
      if (!opaco) saltar = true;
      return;
    }
    agregar(d.color);
  }

  elemento.visitAncestorElements((ancestro) {
    if (ignorados.contains(ancestro)) {
      saltar = true;
      return false;
    }
    final w = ancestro.widget;
    // Un ícono se dibuja como texto, pero no lo es: WCAG le pide otra cosa
    if (w is Icon) {
      saltar = true;
      return false;
    }
    if (w is Opacity) opacidad *= w.opacity;
    if (w is FadeTransition) opacidad *= w.opacity.value;
    if (w is ButtonStyleButton && !w.enabled) {
      saltar = true;
      return false;
    }
    if (opaco) return true;
    // Container no cuenta: pinta con el ColoredBox o el DecoratedBox que arma
    // por dentro (contarlo duplicaría su color).
    if (w is ColoredBox) agregar(w.color);
    if (w is DecoratedBox && w.position == DecorationPosition.background) {
      decoracion(w.decoration);
    }
    if (w is Ink) decoracion(w.decoration);
    if (w is Material && w.type != MaterialType.transparency) {
      agregar(w.color ?? Theme.of(ancestro).canvasColor);
    }
    return !saltar;
  });
  if (saltar || opacidad < 0.05) return null;
  // De atrás hacia adelante: lo más lejano primero
  var fondo = Colors.white;
  for (final color in colores.reversed) {
    fondo = Color.alphaBlend(color, fondo);
  }
  return (fondo: fondo, opacidad: opacidad);
}
