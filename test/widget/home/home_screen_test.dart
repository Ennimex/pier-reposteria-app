// test/widget/home/home_screen_test.dart — el inicio arma sus secciones con
// lo que expone HomeViewModel (MVVM, Fase 4), sin red: carrusel, promociones
// por tipo, categorías, productos, reseñas, sucursales y pedido activo.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/frases_inicio.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/data/services/preferencias_service.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:pier_reposteria/ui/home/widgets/home_carrusel.dart';
import 'package:pier_reposteria/ui/home/widgets/home_screen.dart';
import 'package:pier_reposteria/ui/orders/widgets/order_detail_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';
import 'package:pier_reposteria/ui/public/widgets/contact_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

Map<String, dynamic> _producto(int id, String nombre,
        {bool popular = false, num rating = 4.5, bool nuevo = false}) =>
    {
      'id': id,
      'nombre': nombre,
      'descripcion': 'Rico $nombre',
      'precio_chico': 300,
      'categoria': 'Pasteles',
      'imagen_url': '',
      'popular': popular,
      'es_nuevo': nuevo,
      'activo': true,
      'rating': rating,
      'reviews': 3,
    };

final String _fin = DateTime.now().add(const Duration(days: 2)).toIso8601String();

/// Las frases que pueden ir bajo el saludo (lib/config/frases_inicio.dart).
final Set<String> _todasLasFrases = {
  ...frasesManana,
  ...frasesTarde,
  ...frasesNoche,
  for (final frases in frasesPorTemporada.values) ...frases,
  for (final fecha in fechasEspeciales) ...fecha.frases,
};

Map<String, dynamic> _promo(String tipo, int productoId, String nombre) => {
      'tipo': tipo,
      'producto_id': productoId,
      'producto_nombre': nombre,
      'producto_imagen': '',
      'precio_chico': 300,
      'descuento_porcentaje': 10,
      'fecha_fin': _fin,
      'titulo_banner': 'Promo $nombre',
      'subtitulo_banner': 'Solo hoy',
      'nombre_temporada': 'Día de Muertos',
      'badge_destacado': 'Favorito',
    };

FakeApiClient _backend({Map<String, dynamic>? contacto}) =>
    FakeApiClient(respuestas: {
      ApiConstants.productos: {
        'success': true,
        'productos': [
          _producto(1, 'Chocoflan', popular: true),
          _producto(2, 'Pay de queso', nuevo: true),
          _producto(3, 'Rosca'),
        ],
      },
      ApiConstants.promocionesActivas: {
        'success': true,
        'promociones': [
          {
            'tipo': 'banner',
            'titulo_banner': 'Gran venta',
            'subtitulo_banner': 'Todo el mes',
            'descripcion_banner': 'En toda la tienda',
            'codigo_descuento': 'PIER10',
            'fecha_fin': _fin,
          },
          _promo('relampago', 1, 'Chocoflan'),
          _promo('relampago', 3, 'Rosca'),
          _promo('temporada', 2, 'Pay de queso'),
          _promo('destacado', 99, 'Fuera de catálogo'),
        ],
      },
      ApiConstants.categorias: {
        'success': true,
        'categorias': [
          {'id': 1, 'nombre': 'Pasteles'},
          {'id': 2, 'nombre': 'Galletas'},
        ],
      },
      ApiConstants.resenasDestacadas: {
        'success': true,
        'resenas': [
          {
            'autor_nombre': 'Ana',
            'autor_apellido': 'García',
            'producto_nombre': 'Chocoflan',
            'rating': 5,
            'comentario': 'El mejor flan',
          },
        ],
      },
      ApiConstants.configuracionSeccion('contacto'): {
        'success': true,
        'config': contacto ?? {'direccion': 'Centro, Pachuca'},
      },
      ApiConstants.configuracionSeccion('personalizacion'): {
        'success': true,
        'config': <String, dynamic>{},
      },
      ApiConstants.configuracionSeccion('inicio'): {
        'success': true,
        'config': <String, dynamic>{},
      },
      ApiConstants.login: {
        'success': true,
        'token': 'jwt',
        'user': {'id': 1, 'nombre': 'Ana María', 'email': 'ana@pier.mx'},
      },
      ApiConstants.productosComprados: {
        'success': true,
        'productos': [
          {'id': 3, 'nombre': 'Rosca', 'precio_unitario': 280},
        ],
      },
      ApiConstants.misPedidos: {
        'success': true,
        'pedidos': [
          {
            'id': 6,
            'numero': 'P-6',
            'estado': 'listo',
            'tipo_entrega': 'domicilio',
            'items': <dynamic>[],
          },
        ],
      },
      ApiConstants.notificaciones: {'success': true, 'notificaciones': <dynamic>[]},
    });

Future<FakeApiClient> _montar(WidgetTester tester,
    {bool conSesion = false, Map<String, dynamic>? contacto}) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = _backend(contacto: contacto);
  await tester.pumpApp(const HomeScreen(), api: api);
  if (conSesion) {
    await tester.iniciarSesion(find.byType(HomeScreen));
  }
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return api;
}

/// Siempre la última de las frases que tocan: así se sabe cuál sale.
class _Ultima implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

/// El Inicio sin sesión con un ViewModel cuyo [reloj] decide la frase.
Future<void> _montarConFrase(
    WidgetTester tester, FakeApiClient api, DateTime Function() reloj) async {
  tester.view.physicalSize = const Size(1080, 9000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpApp(
    HomeScreen(
      viewModel: HomeViewModel(
        productosRepo: ProductosRepositoryRemote(api: api),
        resenasRepo: ResenasRepositoryRemote(api: api),
        configRepo: ConfiguracionRepositoryRemote(api: api),
        pedidosRepo: PedidosRepositoryRemote(api: api),
        reloj: reloj,
        azar: _Ultima(),
      ),
    ),
    api: api,
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Desmonta para cancelar el carrusel y el sondeo de notificaciones.
Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('HomeScreen', () {
    testWidgets('pinta carrusel, promociones, categorías, productos y reseñas',
        (tester) async {
      await _montar(tester);

      expect(find.text('Bienvenido'), findsOneWidget);
      expect(find.text('Tradición en cada\nRebanada'), findsOneWidget);
      expect(find.text('Gran venta'), findsOneWidget);
      expect(find.textContaining('Chocoflan'), findsWidgets);
      expect(find.text('Galletas'), findsOneWidget);
      expect(find.text('Destacados'), findsOneWidget);
      expect(find.text('Recién llegados'), findsOneWidget);
      expect(find.text('El mejor flan'), findsOneWidget);
      expect(find.text('Encuéntranos'), findsOneWidget);
      expect(find.textContaining('Centro, Pachuca'), findsOneWidget);
      expect(find.text('Pide de nuevo'), findsNothing);

      await _desmontar(tester);
    });

    testWidgets('bajo el saludo va una frase del archivo y se guarda para no '
        'repetirla la próxima vez', (tester) async {
      await _montar(tester);

      final frases = find.byWidgetPredicate(
          (w) => w is Text && _todasLasFrases.contains(w.data));
      expect(frases, findsOneWidget);
      expect(find.text('Descubre algo dulce hoy'), findsNothing);
      final frase = tester.widget<Text>(frases).data;
      final guardada = (await SharedPreferences.getInstance())
          .getString(PreferenciasService.fraseInicioKey);
      expect(guardada, frase);

      await _desmontar(tester);
    });

    testWidgets('al volver a la app en otra parte del día, la frase cambia',
        (tester) async {
      var ahora = DateTime(2027, 3, 3, 9);
      await _montarConFrase(tester, _backend(), () => ahora);
      expect(find.text(frasesManana.last), findsOneWidget);

      // A segundo plano y de regreso, en el orden en que lo manda Android.
      ahora = DateTime(2027, 3, 3, 20, 30);
      const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text(frasesNoche.last), findsOneWidget);
      expect(find.text(frasesManana.last), findsNothing);
      await _desmontar(tester);
    });

    testWidgets('si la temporada llega tarde, la frase se vuelve a elegir con '
        'ella', (tester) async {
      final api = _backend()
        ..responder(ApiConstants.configuracionSeccion('personalizacion'), {
          'success': true,
          'config': {'tema_activo': 'navidad'},
        })
        ..demorar(ApiConstants.configuracionSeccion('personalizacion'),
            const Duration(seconds: 2));
      await _montarConFrase(tester, api, () => DateTime(2026, 12, 15, 21));
      expect(find.text(frasesNoche.last), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text(frasesPorTemporada['navidad']!.last), findsOneWidget);
      expect(find.text(frasesNoche.last), findsNothing);
      await _desmontar(tester);
    });

    testWidgets('el carrusel avanza solo', (tester) async {
      await _montar(tester);

      await tester.pump(HomeCarrusel.intervaloPorOmision);
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Pasteles\nde Autor'), findsOneWidget);
      await _desmontar(tester);
    });

    testWidgets('con sesión saluda, muestra el pedido activo y pide de nuevo',
        (tester) async {
      await _montar(tester, conSesion: true);
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Hola, Ana'), findsOneWidget);
      expect(find.text('Pedido #P-6 listo, buscando repartidor'),
          findsOneWidget);
      expect(find.text('Pide de nuevo'), findsOneWidget);

      await tester.tap(find.text('Pedido #P-6 listo, buscando repartidor'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(OrderDetailScreen), findsOneWidget);

      await _desmontar(tester);
    });

    testWidgets('dos sucursales en la configuración pintan dos tarjetas',
        (tester) async {
      await _montar(tester, contacto: {
        'direccion': 'Centro',
        'horarios': [
          {'sucursal': 'Repostería', 'horario': '9 a 8', 'descripcion': 'Pasteles'},
          {'sucursal': 'Cafetería', 'horario': '8 a 10'},
        ],
      });

      expect(find.text('Repostería'), findsOneWidget);
      expect(find.text('Cafetería'), findsWidgets);
      expect(find.text('9 a 8'), findsOneWidget);

      await tester.tap(find.text('Repostería'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ContactScreen), findsOneWidget);

      await _desmontar(tester);
    });

    testWidgets('tocar un producto abre su detalle', (tester) async {
      await _montar(tester);

      await tester.tap(find.text('Rico Rosca').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      await _desmontar(tester);
    });
  });
}
