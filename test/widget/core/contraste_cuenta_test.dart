// test/widget/core/contraste_cuenta_test.dart — el contraste de los textos
// de las demás pantallas del cliente con cada una de las 11 paletas (#400):
// notificaciones, «Mi Perfil», reembolsos (en cada estado), escribir una
// reseña y las opiniones de un producto. Todo texto normal pide 4.5:1 y el
// grande, 3:1.
//
// Los rellenos de las paletas no cambian: son espejo de la web. Lo que se
// ajusta es el color del texto.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/notificaciones_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/reembolsos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/ui/core/state/notification_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/profile_screen.dart';
import 'package:pier_reposteria/ui/notifications/view_model/notifications_view_model.dart';
import 'package:pier_reposteria/ui/notifications/widgets/notifications_screen.dart';
import 'package:pier_reposteria/ui/refunds/view_model/refunds_view_model.dart';
import 'package:pier_reposteria/ui/refunds/widgets/refunds_screen.dart';
import 'package:pier_reposteria/ui/reviews/view_model/create_review_view_model.dart';
import 'package:pier_reposteria/ui/reviews/view_model/product_reviews_view_model.dart';
import 'package:pier_reposteria/ui/reviews/widgets/create_review_screen.dart';
import 'package:pier_reposteria/ui/reviews/widgets/product_reviews_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

final _producto = Product(
  id: '36',
  nombre: 'Fresa Matcha Bliss',
  precio: 320,
  imagenUrl: '',
  descripcion: '',
  categoria: 'Pasteles',
);

/// El backend falso con [tema] elegido en el panel, la sesión de un cliente
/// y [extra].
FakeApiClient _api(TemaPier tema, Map<String, dynamic> extra) => FakeApiClient(
  respuestas: {
    ApiConstants.configuracionSeccion('personalizacion'): {
      'success': true,
      'config': {'modo_auto': false, 'tema_activo': tema.id},
    },
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {'id': 1, 'nombre': 'Ana', 'email': 'ana@pier.mx', 'rol': 'cliente'},
    },
    ...extra,
  },
);

Future<void> _montar(
  WidgetTester tester,
  TemaPier tema,
  FakeApiClient api,
  Widget pantalla,
) async {
  tester.view
    ..physicalSize = const Size(360, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    MultiProvider(providers: dependencias(api), child: appConTema(pantalla)),
  );
  await tester.iniciarSesion(find.byWidget(pantalla));
  await tester.pump();
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(
    AppColors.pierVerde,
    tema.colores.verde,
    reason: 'la paleta que se mide es la de ${tema.nombre}',
  );
}

void _sinTextosMalos(
  WidgetTester tester,
  String donde, {
  List<Finder> ignorarDentroDe = const [],
}) {
  final malos = textosConPocoContraste(tester, ignorarDentroDe: ignorarDentroDe);
  expect(malos, isEmpty, reason: '$donde:\n${malos.join('\n')}');
}

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  for (final tema in catalogoTemas) {
    group(tema.nombre, () {
      testWidgets('notificaciones leídas y sin leer', (tester) async {
        final api = _api(tema, {
          ApiConstants.notificaciones: {
            'success': true,
            'notificaciones': [
              {
                'id': 1,
                'tipo': 'pedido',
                'titulo': 'Tu pedido está listo',
                'mensaje': 'Pasa por él a la sucursal',
                'leida': false,
                'created_at': '2026-10-10T17:30:00',
              },
              {
                'id': 2,
                'tipo': 'promocion',
                'titulo': 'Temporada de fresas',
                'mensaje': '2x1 en pays',
                'leida': true,
                'created_at': '2026-10-01T12:00:00',
              },
            ],
          },
        });
        await _montar(
          tester,
          tema,
          api,
          NotificationsScreen(
            viewModel: NotificationsViewModel(
              notificaciones: NotificationProvider(
                repo: NotificacionesRepositoryRemote(api: api),
              ),
              ahora: () => DateTime(2026, 10, 10, 18),
            ),
          ),
        );
        expect(find.text('Tu pedido está listo'), findsOneWidget);
        _sinTextosMalos(tester, 'notificaciones');
      });

      testWidgets('«Mi Perfil» con favoritos y pedidos', (tester) async {
        final api = _api(tema, {
          ApiConstants.favoritos: {
            'success': true,
            'favoritos': [
              {'id': 36, 'nombre': 'Fresa Matcha Bliss', 'categoria': 'Pasteles'},
            ],
          },
          ApiConstants.misPedidos: {
            'success': true,
            'pedidos': [
              {'id': 1, 'numero': 'PIER-1', 'estado': 'pendiente', 'total': '320'},
              {'id': 2, 'numero': 'PIER-2', 'estado': 'entregado', 'total': '540'},
              {'id': 3, 'numero': 'PIER-3', 'estado': 'cancelado', 'total': '90'},
            ],
          },
        });
        await _montar(
          tester,
          tema,
          api,
          ProfileScreen(
            viewModel: ProfileViewModel(
              favoritosRepo: FavoritosRepositoryRemote(api: api),
              pedidosRepo: PedidosRepositoryRemote(api: api),
            ),
          ),
        );
        _sinTextosMalos(tester, 'mi perfil');
      });

      testWidgets('reembolsos en cada estado', (tester) async {
        Map<String, dynamic> reembolso(int id, String estado) => {
          'id': id,
          'pedido_numero': 'PIER-$id',
          'monto': '640',
          'motivo': 'producto_danado',
          'estado': estado,
          'respuesta_admin': estado == 'pendiente' ? null : 'Respuesta de Pier',
          'created_at': '2026-10-01T18:00:00',
        };
        final api = _api(tema, {
          ApiConstants.misReembolsos: {
            'success': true,
            'reembolsos': [
              reembolso(1, 'pendiente'),
              reembolso(2, 'aprobado'),
              reembolso(3, 'procesado'),
              reembolso(4, 'rechazado'),
            ],
          },
          ApiConstants.misPedidos: {
            'success': true,
            'pedidos': [
              {'id': 9, 'numero': 'PIER-9', 'estado': 'completado', 'total': '640'},
            ],
          },
        });
        await _montar(
          tester,
          tema,
          api,
          RefundsScreen(
            viewModel: RefundsViewModel(
              reembolsosRepo: ReembolsosRepositoryRemote(api: api),
              pedidosRepo: PedidosRepositoryRemote(api: api),
            ),
          ),
        );
        // La pestaña elegida va sobre el indicador que pinta el TabBar (no
        // un ancestro), del relleno verde: su texto es textoSobreRelleno.
        _sinTextosMalos(
          tester,
          'reembolsos',
          ignorarDentroDe: [find.widgetWithText(Tab, 'Mis Solicitudes')],
        );
      });

      testWidgets('escribir una reseña', (tester) async {
        final api = _api(tema, {});
        await _montar(
          tester,
          tema,
          api,
          CreateReviewScreen(
            product: _producto,
            viewModel: CreateReviewViewModel(
              repo: ResenasRepositoryRemote(api: api),
              productoId: _producto.id,
            ),
          ),
        );
        _sinTextosMalos(tester, 'escribir una reseña');
      });

      testWidgets('opiniones de un producto', (tester) async {
        final api = _api(tema, {
          ApiConstants.resenasPorProducto('36'): {
            'success': true,
            'resenas': [
              {
                'id': 1,
                'rating': 5,
                'titulo': 'Delicioso',
                'comentario': 'El mejor pastel',
                'util_count': 3,
                'verificada': true,
                'autor_nombre': 'Ana',
                'autor_apellido': 'García',
                'respuesta_negocio': 'Gracias por tu compra',
              },
              {
                'id': 2,
                'rating': 3,
                'comentario': 'Regular',
                'autor_nombre': 'Luis',
              },
            ],
          },
        });
        await _montar(
          tester,
          tema,
          api,
          ProductReviewsScreen(
            product: _producto,
            viewModel: ProductReviewsViewModel(
              repo: ResenasRepositoryRemote(api: api),
              productoId: _producto.id,
            ),
          ),
        );
        expect(find.text('El mejor pastel'), findsOneWidget);
        _sinTextosMalos(tester, 'opiniones');
      });
    });
  }
}
