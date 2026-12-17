// test/unitarias/auth/more_view_model_test.dart — pestaña «Más» (MVVM, Fase 3) sin
// red: contacto de «Encuéntranos» y contadores según la sesión.
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/info_contacto.dart';
import 'package:pier_reposteria/ui/more/view_model/more_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';

final String _contacto = ApiConstants.configuracionSeccion('contacto');
const String _pedidos = ApiConstants.misPedidos;
const String _favIds = ApiConstants.favoritosIds;
const String _favoritos = ApiConstants.favoritos;

Map<String, dynamic> _favorito(int id, String nombre) =>
    {'id': id, 'nombre': nombre, 'categoria': 'Pasteles'};
const String _resenas = ApiConstants.misResenas;

Map<String, dynamic> _conDatos() => {
      _contacto: {
        'success': true,
        'config': {
          'telefono': '921 000 0000',
          'direccion': 'Av. Siempre Viva 742',
        },
      },
      _pedidos: {
        'success': true,
        'pedidos': [
          {'id': 1},
          {'id': 2},
        ],
      },
      _favIds: {
        'success': true,
        'ids': [36, 40, 41],
      },
      _favoritos: {
        'success': true,
        'favoritos': [
          _favorito(36, 'Fresa Matcha Bliss'),
          _favorito(40, 'Pay de queso'),
          _favorito(41, 'Chocoflan'),
        ],
      },
      _resenas: {
        'success': true,
        'resenas': [
          {'id': 5},
        ],
      },
    };

MoreViewModel _vm(FakeApiClient api) => MoreViewModel(
      configRepo: ConfiguracionRepositoryRemote(api: api),
      pedidosRepo: PedidosRepositoryRemote(api: api),
      favoritosRepo: FavoritosRepositoryRemote(api: api),
      resenasRepo: ResenasRepositoryRemote(api: api),
    );

void main() {
  // El contacto que llega se guarda en el teléfono (#312): cada prueba
  // empieza sin copia.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Repositorios y modelo', () {
    test('InfoContacto lee la dirección; vacía = null', () {
      expect(
        InfoContacto.fromConfig({'direccion': 'Calle 5'}).direccion,
        'Calle 5',
      );
      expect(InfoContacto.fromConfig({}).direccion, isNull);
    });

    test('listarIds tipa los ids como texto', () async {
      final api = FakeApiClient(respuestas: _conDatos());

      expect(await FavoritosRepositoryRemote(api: api).listarIds(),
          ['36', '40', '41']);
      expect(api.llamo(_favIds, metodo: 'GET-Auth'), isTrue);
    });
  });

  group('MoreViewModel', () {
    test('carga el contacto', () async {
      final vm = _vm(FakeApiClient(respuestas: _conDatos()));
      expect(vm.cargandoContacto, isTrue);

      await vm.cargarContacto();

      expect(vm.cargandoContacto, isFalse);
      expect(vm.contacto.telefono, '921 000 0000');
      expect(vm.contacto.direccion, 'Av. Siempre Viva 742');
      expect(vm.contacto.email, isNull); // la vista usa BusinessInfo
    });

    test('si el contacto falla queda vacío', () async {
      final api = FakeApiClient()..fallar(_contacto, 'Caído');
      final vm = _vm(api);

      await vm.cargarContacto();

      expect(vm.cargandoContacto, isFalse);
      expect(vm.contacto.telefono, isNull);
    });

    // #312: sin red al abrir, «Encuéntranos» mostraba los datos de respaldo
    // aunque antes ya hubiera llegado el contacto real.
    test('sin red usa el último contacto que llegó', () async {
      final api = FakeApiClient(respuestas: _conDatos());
      await _vm(api).cargarContacto();
      await pumpEventQueue(); // se guarda sin esperarlo

      api.fallar(_contacto, 'Sin conexión');
      final vm = _vm(api);
      await vm.cargarContacto();

      expect(vm.cargandoContacto, isFalse);
      expect(vm.contacto.telefono, '921 000 0000');
      expect(vm.contacto.direccion, 'Av. Siempre Viva 742');
    });

    test('al volver a la pestaña lo pide otra vez solo si no había llegado',
        () async {
      final api = FakeApiClient()..fallar(_contacto, 'Sin conexión');
      final vm = _vm(api);
      await vm.cargarContacto();
      expect(vm.contacto.telefono, isNull);

      api.responder(_contacto, _conDatos()[_contacto] as Map<String, dynamic>);
      await vm.reintentarContacto();
      expect(vm.contacto.telefono, '921 000 0000');

      final pedidas = api.llamadas.where((l) => l.endpoint == _contacto).length;
      await vm.reintentarContacto();
      expect(api.llamadas.where((l) => l.endpoint == _contacto),
          hasLength(pedidas), reason: 'ya llegó: no se vuelve a pedir');
    });

    test('con sesión cuenta pedidos, favoritos y reseñas', () async {
      final api = FakeApiClient(respuestas: _conDatos());
      final vm = _vm(api);

      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');

      expect(vm.cargandoStats, isFalse);
      expect(vm.totalPedidos, 2);
      expect(vm.totalFavoritos, 3);
      expect(vm.totalResenas, 1);
    });

    test('un contador que falla queda en 0 sin afectar a los demás',
        () async {
      final api = FakeApiClient(respuestas: _conDatos())
        ..fallar(_favoritos, 'Token expirado');
      final vm = _vm(api);

      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');

      expect(vm.totalPedidos, 2);
      expect(vm.totalFavoritos, 0);
      expect(vm.totalResenas, 1);
    });

    test('la misma sesión no vuelve a pedir; al salir quedan en 0', () async {
      final api = FakeApiClient(respuestas: _conDatos());
      final vm = _vm(api);
      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');
      final llamadas = api.llamadas.length;

      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');
      expect(api.llamadas.length, llamadas);

      await vm.actualizarSesion(autenticado: false, email: null);
      expect(vm.totalPedidos, 0);
      expect(vm.totalFavoritos, 0);
      expect(vm.totalResenas, 0);
      expect(vm.cargandoStats, isFalse);
      expect(api.llamadas.length, llamadas);
    });

    test('si la sesión cambia a media carga, no pisa los números nuevos',
        () async {
      final api = FakeApiClient(respuestas: _conDatos())
        ..demorar(_pedidos, const Duration(milliseconds: 30));
      final vm = _vm(api);

      final primera =
          vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');
      await vm.actualizarSesion(autenticado: false, email: null);
      await primera;

      expect(vm.totalPedidos, 0);
      expect(vm.cargandoStats, isFalse);
    });

    test('como invitado no pide nada', () async {
      final api = FakeApiClient(respuestas: _conDatos());
      final vm = _vm(api);

      await vm.actualizarSesion(autenticado: false, email: null);

      expect(vm.cargandoStats, isFalse);
      expect(api.llamadas, isEmpty);
    });
  });

  // #410: el favorito de un producto (o de una categoría) dado de baja sigue
  // en GET /favoritos/ids, pero GET /favoritos ya no lo manda y «Mis
  // Favoritos» no lo muestra. El contador cuenta lo que se ve.
  group('Favoritos (#410)', () {
    test('no cuenta el favorito de un producto dado de baja', () async {
      final api = FakeApiClient(respuestas: _conDatos())
        ..responder(_favoritos, {
          'success': true,
          'favoritos': [
            _favorito(36, 'Americano'),
            _favorito(40, 'Chocoflan'),
          ],
        });
      final vm = _vm(api);

      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');

      expect(vm.totalFavoritos, 2, reason: 'los 2 de la lista, no los 3 ids');
      expect(api.llamo(_favIds, metodo: 'GET-Auth'), isFalse);
    });

    test('quitar un favorito en otra pantalla actualiza el contador',
        () async {
      final api = FakeApiClient(respuestas: {
        ..._conDatos(),
        ApiConstants.favoritoById('36'): {'success': true},
      });
      final favoritos = FavoritosRepositoryRemote(api: api);
      final vm = MoreViewModel(
        configRepo: ConfiguracionRepositoryRemote(api: api),
        pedidosRepo: PedidosRepositoryRemote(api: api),
        favoritosRepo: favoritos,
        resenasRepo: ResenasRepositoryRemote(api: api),
      );
      addTearDown(vm.dispose);
      await vm.actualizarSesion(autenticado: true, email: 'ana@pier.mx');
      expect(vm.totalFavoritos, 3);

      // «Mis Favoritos» quita uno: el servidor ya manda 2
      api.responder(_favoritos, {
        'success': true,
        'favoritos': [
          _favorito(40, 'Pay de queso'),
          _favorito(41, 'Chocoflan'),
        ],
      });
      var avisos = 0;
      vm.addListener(() => avisos++);
      await favoritos.quitar('36');
      await pumpEventQueue();

      expect(vm.totalFavoritos, 2);
      expect(avisos, 1);
    });

    test('sin sesión, un cambio de favoritos no pide nada', () async {
      final api = FakeApiClient(respuestas: {
        ..._conDatos(),
        ApiConstants.favoritoById('36'): {'success': true},
      });
      final favoritos = FavoritosRepositoryRemote(api: api);
      final vm = MoreViewModel(
        configRepo: ConfiguracionRepositoryRemote(api: api),
        pedidosRepo: PedidosRepositoryRemote(api: api),
        favoritosRepo: favoritos,
        resenasRepo: ResenasRepositoryRemote(api: api),
      );
      addTearDown(vm.dispose);
      await vm.actualizarSesion(autenticado: false, email: null);

      await favoritos.quitar('36');
      await pumpEventQueue();

      expect(api.llamo(_favoritos, metodo: 'GET-Auth'), isFalse);
      expect(vm.totalFavoritos, 0);
    });
  });
}
