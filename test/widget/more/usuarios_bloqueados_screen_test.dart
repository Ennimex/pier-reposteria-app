// test/widget/more/usuarios_bloqueados_screen_test.dart — «Usuarios
// bloqueados» (#407): se abre desde Mi Perfil, muestra a quién bloqueó la
// cuenta con sesión (no a quién bloqueó otra cuenta en el mismo celular) y
// «Desbloquear» lo quita de la lista y del celular.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository_local.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/view_model/usuarios_bloqueados_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/profile_screen.dart';
import 'package:pier_reposteria/ui/more/widgets/usuarios_bloqueados_screen.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

/// Lo que ya hay guardado: la cuenta 1 bloqueó a Luis y a Marta; la 2, a
/// Rosa.
final Map<String, Object> _guardado = {
  BloqueosRepositoryLocal.llave('1'): jsonEncode([
    {'id': '8', 'nombre': 'Luis P.', 'desde': '2026-12-03T18:00:00Z'},
    {'id': '9', 'nombre': 'Marta R.', 'desde': '2026-12-10T18:00:00Z'},
  ]),
  BloqueosRepositoryLocal.llave('2'): jsonEncode([
    {'id': '5', 'nombre': 'Rosa M.', 'desde': '2026-12-01T18:00:00Z'},
  ]),
};

/// Inicio de sesión de la cuenta [id].
FakeApiClient _backend({int id = 1}) => FakeApiClient(
  respuestas: {
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {
        'id': id,
        'nombre': 'Ana',
        'email': 'ana@pier.mx',
        'rol': 'cliente',
      },
    },
    ApiConstants.favoritos: {'success': true, 'favoritos': <Object>[]},
    ApiConstants.misPedidos: {'success': true, 'pedidos': <Object>[]},
  },
);

/// Monta la lista de la cuenta [cuenta] directamente.
Future<void> _montar(
  WidgetTester tester, {
  String cuenta = '1',
  Map<String, Object> preferencias = const {},
}) async {
  await tester.pumpApp(
    UsuariosBloqueadosScreen(
      viewModel: UsuariosBloqueadosViewModel(
        repo: BloqueosRepositoryLocal(),
        cuentaId: cuenta,
      ),
    ),
    preferencias: preferencias,
  );
  await tester.pumpAndSettle();
}

/// Abre Mi Perfil con la sesión de la cuenta [id] y toca «Usuarios
/// bloqueados».
Future<void> _abrirDesdeMiPerfil(WidgetTester tester, {required int id}) async {
  final api = _backend(id: id);
  await tester.pumpApp(
    ProfileScreen(
      viewModel: ProfileViewModel(
        favoritosRepo: FavoritosRepositoryRemote(api: api),
        pedidosRepo: PedidosRepositoryRemote(api: api),
      ),
    ),
    api: api,
    preferencias: _guardado,
  );
  await tester.iniciarSesion(find.byType(ProfileScreen));
  await tester.pumpAndSettle();
  await tester.tap(find.text(UsuariosBloqueadosScreen.titulo));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin bloqueados dice cómo se agregan', (tester) async {
    await _montar(tester);

    expect(find.text(UsuariosBloqueadosScreen.vacio), findsOneWidget);
    expect(find.text(UsuariosBloqueadosScreen.vacioDetalle), findsOneWidget);
    expect(find.text(UsuariosBloqueadosScreen.desbloquear), findsNothing);
  });

  testWidgets('muestra a cada uno con la fecha, el más reciente primero', (
    tester,
  ) async {
    await _montar(tester, preferencias: _guardado);

    expect(find.text(UsuariosBloqueadosScreen.explicacion), findsOneWidget);
    final marta = tester.getTopLeft(find.text('Marta R.'));
    final luis = tester.getTopLeft(find.text('Luis P.'));
    expect(marta.dy, lessThan(luis.dy));
    expect(find.text('Desde el 10/12/2026'), findsOneWidget);
    expect(find.text('Desde el 03/12/2026'), findsOneWidget);
    expect(find.text('Rosa M.'), findsNothing, reason: 'es de la cuenta 2');
  });

  testWidgets('«Desbloquear» lo quita de la lista y del celular', (
    tester,
  ) async {
    await _montar(tester, preferencias: _guardado);

    await tester.tap(find.text(UsuariosBloqueadosScreen.desbloquear).last);
    await tester.pumpAndSettle();

    expect(find.text('Luis P.'), findsNothing);
    expect(find.text('Marta R.'), findsOneWidget);
    expect(
      find.text(UsuariosBloqueadosScreen.avisoDesbloqueado('Luis P.')),
      findsOneWidget,
    );
    final guardados = await BloqueosRepositoryLocal().bloqueados('1');
    expect(guardados.map((u) => u.id), ['9']);
    expect(
      (await BloqueosRepositoryLocal().bloqueados('2')).map((u) => u.id),
      ['5'],
      reason: 'la otra cuenta no cambia',
    );

    await tester.tap(find.text(UsuariosBloqueadosScreen.desbloquear));
    await tester.pumpAndSettle();
    expect(find.text(UsuariosBloqueadosScreen.vacio), findsOneWidget);
  });

  group('Desde Mi Perfil', () {
    testWidgets('la cuenta 1 ve a los que bloqueó ella', (tester) async {
      await _abrirDesdeMiPerfil(tester, id: 1);

      expect(find.byType(UsuariosBloqueadosScreen), findsOneWidget);
      expect(find.text('Luis P.'), findsOneWidget);
      expect(find.text('Marta R.'), findsOneWidget);
      expect(find.text('Rosa M.'), findsNothing);
    });

    testWidgets('la cuenta 2, en el mismo celular, solo los suyos', (
      tester,
    ) async {
      await _abrirDesdeMiPerfil(tester, id: 2);

      expect(find.text('Rosa M.'), findsOneWidget);
      expect(find.text('Luis P.'), findsNothing);
      expect(find.text('Marta R.'), findsNothing);
    });
  });
}
