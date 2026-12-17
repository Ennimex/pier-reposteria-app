// test/widget/core/colores_rol_test.dart — color fijo de cada panel (#397):
// con sesión del personal o del repartidor se aplica la paleta de su rol, sin
// temporada; el cliente sigue con la temporada. Todo color de rol que lleva
// texto blanco da 4.5:1 o más.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/domain/models/comanda.dart';
import 'package:pier_reposteria/domain/models/entrega_model.dart';
import 'package:pier_reposteria/ui/atencion/widgets/atencion_partes.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_partes.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/core/themes/colores_rol.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/core/themes/text_styles.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/repartidor_ui.dart';
import 'package:provider/provider.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

const _roles = [
  'empleado',
  'gerencia',
  'direccion_general',
  'hornos',
  'decoracion',
  'repartidor',
];

final PaletaPier _navidad = temaPorId('navidad')!.colores;

FakeApiClient _conTemporada(String tema) => FakeApiClient()
  ..responder(ApiConstants.configuracionSeccion('personalizacion'), {
    'success': true,
    'config': {'modo_auto': false, 'tema_activo': tema},
  });

late FakeApiClient _api;

/// Monta la app con la temporada [tema] ya aplicada y devuelve el contexto.
Future<BuildContext> _montar(WidgetTester tester,
    {String tema = 'navidad'}) async {
  _api = _conTemporada(tema);
  await tester.pumpApp(const SizedBox(), api: _api);
  final contexto = tester.element(find.byType(SizedBox))
    // Como MyApp, que lo observa desde que abre la app.
    ..read<TemaProvider>();
  await tester.pump();
  return contexto;
}

void _abrir(BuildContext contexto, String rol) => contexto
    .read<AuthProvider>()
    .abrirSesion({'id': 1, 'nombre': 'Rosa', 'rol': rol});

void main() {
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  group('paleta según la sesión', () {
    testWidgets('sin sesión se ve la temporada', (tester) async {
      await _montar(tester);
      expect(AppColors.pierVerde, _navidad.verde);
    });

    for (final rol in _roles) {
      testWidgets('$rol: su color fijo, aunque sea temporada de Navidad',
          (tester) async {
        final contexto = await _montar(tester);

        _abrir(contexto, rol);
        await tester.pump();

        expect(AppColors.pierVerde, paletaDeRol(rol)!.verde);
        expect(contexto.read<TemaProvider>().tema.id, 'navidad');
      });
    }

    testWidgets('el cliente sigue con la temporada', (tester) async {
      final contexto = await _montar(tester);

      _abrir(contexto, 'cliente');
      await tester.pump();

      expect(AppColors.pierVerde, _navidad.verde);
    });

    testWidgets('al cerrar sesión vuelve la temporada', (tester) async {
      final contexto = await _montar(tester);
      _abrir(contexto, 'gerencia');
      await tester.pump();

      // Borra lo guardado en el teléfono: E/S real, fuera del reloj falso.
      await tester
          .runAsync(() => contexto.read<AuthProvider>().cerrarSesionLocal());
      await tester.pump();

      expect(AppColors.pierVerde, _navidad.verde);
    });

    testWidgets('si cambia la temporada, el personal conserva su color',
        (tester) async {
      final contexto = await _montar(tester);
      _abrir(contexto, 'hornos');
      await tester.pump();
      final tema = contexto.read<TemaProvider>();

      // Dirección cambia el tema a Primavera desde el panel.
      _api.responder(ApiConstants.configuracionSeccion('personalizacion'), {
        'success': true,
        'config': {'modo_auto': false, 'tema_activo': 'primavera'},
      });
      await tema.resolverTema();

      expect(tema.tema.id, 'primavera');
      expect(AppColors.pierVerde, paletaHornos.verde);
    });
  });

  group('contraste de los colores de rol', () {
    for (final rol in _roles) {
      test('$rol: su color con texto blanco da 4.5:1 o más', () {
        final paleta = paletaDeRol(rol)!;
        expect(contraste(paleta.verde, Colors.white),
            greaterThanOrEqualTo(contrasteMinimoTexto));
        expect(contraste(paleta.verdeRelleno, Colors.white),
            greaterThanOrEqualTo(contrasteMinimoTexto));
        expect(contraste(paleta.verdePositivo, Colors.white),
            greaterThanOrEqualTo(contrasteMinimoTexto));
      });
    }

    test('personal: el ámbar de aviso se lee como texto, sobre su tinte y '
        'con texto blanco encima', () {
      for (final rol in _roles.where((r) => r != 'repartidor')) {
        final ambar = paletaDeRol(rol)!.doradoOscuro;
        final tinte =
            Color.alphaBlend(ambar.withValues(alpha: 0.12), Colors.white);
        expect(contraste(ambar, Colors.white),
            greaterThanOrEqualTo(contrasteMinimoTexto),
            reason: rol);
        expect(contraste(ambar, tinte),
            greaterThanOrEqualTo(contrasteMinimoTexto),
            reason: rol);
      }
    });

    test('repartidor: el ámbar con texto blanco es #B45309 (5.02:1)', () {
      expect(paletaRepartidor.doradoOscuro, const Color(0xFFB45309));
      expect(contraste(paletaRepartidor.doradoOscuro, Colors.white),
          closeTo(5.02, 0.01));
      expect(paletaRepartidor.dorado, const Color(0xFFD97706));
    });

    testWidgets('decoración: el texto de los avisos va en blanco (4.60:1) y '
        'en Poppins', (tester) async {
      AppColors.aplicarPaleta(paletaDecoracion);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => avisoComandas(context, 'Comanda enterada',
                  color: AppColors.pierVerdeRelleno),
              child: const Text('Avisar'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Avisar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final estilo = tester
          .renderObject<RenderParagraph>(find.text('Comanda enterada'))
          .text
          .style!;
      expect(contraste(estilo.color!, paletaDecoracion.verdeRelleno),
          greaterThanOrEqualTo(contrasteMinimoTexto));
      expect(estilo.fontFamily, AppTextStyles.sans);
    });

    test('hornos y decoración: #C2410C y #DB2777 con texto blanco', () {
      expect(paletaHornos.verde, const Color(0xFFC2410C));
      expect(paletaDecoracion.verde, const Color(0xFFDB2777));
      for (final area in AreaProduccion.values) {
        expect(contraste(area.relleno, Colors.white),
            greaterThanOrEqualTo(contrasteMinimoTexto),
            reason: area.etiqueta);
        // El texto sobre el tinte de su caja, sobre el fondo gris.
        final tinte = Color.alphaBlend(
            area.relleno.withValues(alpha: 0.06), paletaHornos.arena);
        expect(contraste(area.texto, tinte),
            greaterThanOrEqualTo(contrasteMinimoTexto),
            reason: area.etiqueta);
      }
    });
  });

  group('estados positivos con color de rol', () {
    test('van en el verde fijo, no en el color del rol', () {
      for (final rol in _roles) {
        expect(paletaDeRol(rol)!.verdePositivo, const Color(0xFF15803D),
            reason: rol);
      }
    });

    test('con la temporada siguen en el verde del tema', () {
      expect(_navidad.verdePositivo, _navidad.verde);
      expect(temaNormal.colores.verdePositivo, temaNormal.colores.verde);
    });
  });

  group('texto en el color del rol sobre fondos claros', () {
    Color tinte(PaletaPier p, double alfa) =>
        Color.alphaBlend(p.verde.withValues(alpha: alfa), p.arena);

    test('con hornos y decoración se oscurece hasta 4.5:1 sobre su fondo, '
        'su tinte de 8 % y el de 18 %', () {
      for (final paleta in [paletaHornos, paletaDecoracion]) {
        AppColors.aplicarPaleta(paleta);
        for (final fondo in [paleta.arena, tinte(paleta, .08), tinte(paleta, .18)]) {
          expect(contraste(AppColors.textoVerdeSobre(fondo), fondo),
              greaterThanOrEqualTo(contrasteMinimoTexto));
        }
      }
    });

    test('lo que ya cumple se queda igual', () {
      AppColors.aplicarPaleta(paletaGerencia);
      expect(AppColors.textoVerdeSobre(tinte(paletaGerencia, .18)),
          paletaGerencia.verde);
      AppColors.aplicarPaleta(paletaHornos);
      expect(AppColors.textoVerdeSobre(Colors.white), paletaHornos.verde);
    });

    // #397 lo dejaba igual con la temporada; desde #400 también se
    // oscurece lo justo (el verde de Primavera daba 3.30 sobre blanco).
    test('con la temporada se oscurece lo justo si no da 4.5:1 (#400)', () {
      final primavera = temaPorId('primavera')!.colores;
      AppColors.aplicarPaleta(primavera);
      final texto = AppColors.textoVerdeSobre(Colors.white);
      expect(contraste(primavera.verde, Colors.white),
          lessThan(contrasteMinimoTexto));
      expect(contraste(texto, Colors.white),
          greaterThanOrEqualTo(contrasteMinimoTexto));

      AppColors.aplicarPaleta(temaNormal.colores);
      expect(AppColors.textoVerdeSobre(Colors.white), temaNormal.colores.verde,
          reason: 'el que ya cumple no cambia');
    });
  });

  group('texto sobre un tinte', () {
    test('oscurecerHasta no toca un color que ya da 4.5:1', () {
      const azul = Color(0xFF1A2744);
      expect(oscurecerHasta(azul, Colors.white), azul);
    });

    test('oscurecerHasta oscurece el ámbar hasta 4.5:1 sobre su tinte', () {
      const ambar = Color(0xFFD97706);
      final tinte = Color.alphaBlend(
          ambar.withValues(alpha: 0.12), paletaRepartidor.arenaOscuro);
      final texto = oscurecerHasta(ambar, tinte);

      expect(contraste(ambar, tinte), lessThan(contrasteMinimoTexto));
      expect(contraste(texto, tinte),
          greaterThanOrEqualTo(contrasteMinimoTexto));
    });

    // Los roles que abren Atención a clientes, con los colores que le pasan
    // sus pestañas; la etiqueta va sobre su tinte encima de la tarjeta blanca.
    for (final rol in ['empleado', 'gerencia', 'direccion_general']) {
      testWidgets('$rol: las etiquetas de Atención se leen sobre su tinte',
          (tester) async {
        AppColors.aplicarPaleta(paletaDeRol(rol)!);
        final colores = {
          'Resuelta': AppColors.exito,
          'Pendiente': AppColors.pierDoradoOscuro,
          'En proceso': AppColors.textSecondary,
          'Rechazado': AppColors.error,
          'Verificada': AppColors.pierVerde,
        };
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                for (final MapEntry(key: texto, value: color)
                    in colores.entries)
                  EtiquetaAtencion(texto, color: color),
              ],
            ),
          ),
        ));

        for (final MapEntry(key: texto, value: color) in colores.entries) {
          final tinte =
              Color.alphaBlend(color.withValues(alpha: 0.12), Colors.white);
          final escrito = tester.widget<Text>(find.text(texto)).style!.color!;
          expect(contraste(escrito, tinte),
              greaterThanOrEqualTo(contrasteMinimoTexto),
              reason: texto);
        }
      });
    }

    testWidgets('el chip «Asignada» del repartidor se lee sobre su tinte',
        (tester) async {
      AppColors.aplicarPaleta(paletaRepartidor);
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Center(child: EstadoEntregaChip(estado: EstadoEntrega.asignada)),
        ),
      ));

      final texto = tester.widget<Text>(find.text('Asignada')).style!.color!;
      final tinte = Color.alphaBlend(
          AppColors.estadoAsignada.withValues(alpha: 0.12),
          paletaRepartidor.arenaOscuro);
      expect(contraste(texto, tinte),
          greaterThanOrEqualTo(contrasteMinimoTexto));
    });
  });

  test('nombreDeRol: el de cada panel y nada para el cliente', () {
    expect([for (final r in _roles) nombreDeRol(r)], [
      'Empleado',
      'Gerencia',
      'Dirección general',
      'Hornos',
      'Decoración',
      'Repartidor',
    ]);
    expect(nombreDeRol('cliente'), isNull);
    expect(nombreDeRol(null), isNull);
  });
}
