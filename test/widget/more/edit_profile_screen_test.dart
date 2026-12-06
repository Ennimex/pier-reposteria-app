// test/widget/more/edit_profile_screen_test.dart — la vista de «Editar
// Perfil» refleja su ViewModel (MVVM, Fase 3), sin red.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/cuenta_repository_remote.dart';
import 'package:pier_reposteria/ui/core/ui/avatar_usuario.dart';
import 'package:pier_reposteria/ui/more/view_model/edit_profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/edit_profile_screen.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

const String _endpoint = ApiConstants.updateProfileData;

Future<void> _montar(WidgetTester tester, FakeApiClient api) =>
    tester.pumpApp(
      EditProfileScreen(
        viewModel: EditProfileViewModel(
          repo: CuentaRepositoryRemote(api: api),
          usuario: const {
            'nombre': 'Ana',
            'apellido': 'López',
            'email': 'ana@pier.mx',
          },
        ),
      ),
      api: api,
    );

const String _url =
    'https://res.cloudinary.com/pier/image/upload/perfil/ana.webp';

/// Backend con la cuenta de Ana ([avatar]: su foto actual), la subida de la
/// foto y el PUT del perfil, que responde con el `avatar_url` que le mandan.
FakeApiClient _backendConFoto({String? avatar}) => FakeApiClient(respuestas: {
      ApiConstants.login: {
        'success': true,
        'token': 'jwt',
        'user': {
          'id': 9,
          'nombre': 'Ana',
          'apellido': 'López',
          'email': 'ana@pier.mx',
          'rol': 'cliente',
          'avatar_url': avatar,
        },
      },
      ApiConstants.uploadImagen: {
        'success': true,
        'imagen': {'url': _url, 'public_id': 'perfil/ana'},
      },
      _endpoint: (LlamadaApi llamada) => <String, dynamic>{
            'success': true,
            'user': {
              'id': 9,
              'nombre': 'Ana',
              'apellido': 'López',
              'avatar_url': llamada.body?['avatar_url'],
            },
          },
    });

/// Como [_montar], con la sesión de Ana abierta y un selector de fotos falso
/// que entrega siempre la misma foto.
Future<void> _montarConSesion(WidgetTester tester, FakeApiClient api) async {
  await tester.pumpApp(
    EditProfileScreen(
      viewModel: EditProfileViewModel(
        repo: CuentaRepositoryRemote(api: api),
        usuario: const {
          'nombre': 'Ana',
          'apellido': 'López',
          'email': 'ana@pier.mx',
        },
      ),
      elegirFoto: (_) async => '/fotos/ana.jpg',
    ),
    api: api,
  );
  await tester.iniciarSesion(find.byType(EditProfileScreen));
  await tester.pump();
}

String? _fotoDelAvatar(WidgetTester tester) =>
    tester.widget<AvatarUsuario>(find.byType(AvatarUsuario)).fotoUrl;

/// Abre la hoja con «Cambiar foto» y elige [opcion]. Después de escribir, el
/// formulario se desplaza al campo y en la pantalla de prueba (800x600) el
/// texto queda bajo el encabezado fijo: primero se regresa hasta arriba.
Future<void> _cambiarFoto(WidgetTester tester, String opcion) async {
  await tester.drag(
      find.byType(SingleChildScrollView), const Offset(0, 600));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cambiar foto'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion));
}

ElevatedButton _boton(WidgetTester tester) =>
    tester.widget<ElevatedButton>(find.byType(ElevatedButton));

// El botón queda bajo el pliegue en la pantalla de prueba (800x600).
Future<void> _tocarGuardar(WidgetTester tester) async {
  final boton = find.text('Guardar cambios');
  await tester.ensureVisible(boton);
  await tester.tap(boton);
}

void main() {
  group('EditProfileScreen', () {
    testWidgets('el botón se habilita al editar y las iniciales cambian',
        (tester) async {
      await _montar(tester, FakeApiClient());

      expect(find.text('AL'), findsOneWidget);
      expect(_boton(tester).onPressed, isNull);

      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), 'Beto');
      await tester.pump();

      expect(find.text('BL'), findsOneWidget);
      expect(_boton(tester).onPressed, isNotNull);
    });

    testWidgets('al guardar con éxito muestra el aviso y se deshabilita',
        (tester) async {
      final api = FakeApiClient(
        respuestas: {
          _endpoint: {
            'success': true,
            'user': {'nombre': 'Beto', 'apellido': 'López'},
          },
        },
      );
      await _montar(tester, api);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), 'Beto');
      await tester.pump();

      await _tocarGuardar(tester);
      await tester.pump();
      await tester.pump();

      expect(find.text('Perfil actualizado'), findsOneWidget);
      expect(_boton(tester).onPressed, isNull);
    });

    testWidgets('si el backend falla muestra su mensaje', (tester) async {
      final api = FakeApiClient()..fallar(_endpoint, 'Token inválido');
      await _montar(tester, api);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), 'Beto');
      await tester.pump();

      await _tocarGuardar(tester);
      await tester.pump();
      await tester.pump();

      expect(find.text('Token inválido'), findsOneWidget);
    });

    testWidgets('sin nombre no guarda', (tester) async {
      final api = FakeApiClient();
      await _montar(tester, api);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), '');
      await tester.pump();

      await _tocarGuardar(tester);
      await tester.pump();

      expect(find.text('Ingresa tu nombre'), findsOneWidget);
      expect(api.llamo(_endpoint, metodo: 'PUT-Auth'), isFalse);
    });
  });

  group('EditProfileScreen: foto de perfil (#393)', () {
    testWidgets('con avatar_url en la sesión muestra la foto', (tester) async {
      await _montarConSesion(tester, _backendConFoto(avatar: _url));

      expect(_fotoDelAvatar(tester), _url);
      expect(find.text('Cambiar foto'), findsOneWidget);
    });

    testWidgets('tocar la foto o «Cambiar foto» abre la hoja', (tester) async {
      await _montarConSesion(tester, _backendConFoto());

      await tester.tap(find.byType(AvatarUsuario));
      await tester.pumpAndSettle();
      expect(find.text('Tomar foto'), findsOneWidget);

      // Se cierra tocando fuera de la hoja y se abre con el texto.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Tomar foto'), findsNothing);

      await tester.tap(find.text('Cambiar foto'));
      await tester.pumpAndSettle();
      expect(find.text('Tomar foto'), findsOneWidget);
    });

    testWidgets('«Guardar» se deshabilita mientras se sube la foto',
        (tester) async {
      final api = _backendConFoto()
        ..demorar(ApiConstants.uploadImagen, const Duration(seconds: 1));
      await _montarConSesion(tester, api);
      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), 'Beto');
      await tester.pump();
      expect(_boton(tester).onPressed, isNotNull);

      await _cambiarFoto(tester, 'Elegir de la galería');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Mientras sube: ni el botón ni el «Guardar» del encabezado guardan.
      expect(_boton(tester).onPressed, isNull);
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      expect(api.llamo(_endpoint), isFalse);

      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_boton(tester).onPressed, isNotNull);
    });

    testWidgets('lo escrito no se pierde al cambiar la foto', (tester) async {
      await _montarConSesion(tester, _backendConFoto());
      await tester.enterText(find.widgetWithText(TextFormField, 'Ana'), 'Beto');
      await tester.pump();

      await _cambiarFoto(tester, 'Elegir de la galería');
      await tester.pumpAndSettle();

      expect(_fotoDelAvatar(tester), _url);
      expect(find.widgetWithText(TextFormField, 'Beto'), findsOneWidget);
      expect(_boton(tester).onPressed, isNotNull);
    });
  });
}
