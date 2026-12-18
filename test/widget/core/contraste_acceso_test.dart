// test/widget/core/contraste_acceso_test.dart — el contraste de los textos
// de las pantallas de acceso con cada una de las 11 paletas (#400): iniciar
// sesión (también con su aviso de error), registro, «¿Olvidaste tu
// contraseña?», nueva contraseña y verificar el correo. Todo texto normal pide
// 4.5:1 y el grande, 3:1.
//
// Los rellenos de las paletas no cambian: son espejo de la web. Lo que se
// ajusta es el color del texto.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/ui/auth/view_model/login_view_model.dart';
import 'package:pier_reposteria/ui/auth/widgets/forgot_password_screen.dart';
import 'package:pier_reposteria/ui/auth/widgets/login_screen.dart';
import 'package:pier_reposteria/ui/auth/widgets/register_screen.dart';
import 'package:pier_reposteria/ui/auth/widgets/reset_password_screen.dart';
import 'package:pier_reposteria/ui/auth/widgets/verify_email_screen.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';

/// Monta [pantalla] con la paleta de [tema] elegida en el panel (sin esto
/// TemaProvider aplicaría la de la fecha).
Future<void> _montar(WidgetTester tester, TemaPier tema, Widget pantalla) async {
  tester.view
    ..physicalSize = const Size(360, 2000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final api = FakeApiClient(
    respuestas: {
      ApiConstants.configuracionSeccion('personalizacion'): {
        'success': true,
        'config': {'modo_auto': false, 'tema_activo': tema.id},
      },
    },
  );
  await tester.pumpWidget(
    MultiProvider(providers: dependencias(api), child: appConTema(pantalla)),
  );
  await _asentar(tester);
  expect(
    AppColors.pierVerde,
    tema.colores.verde,
    reason: 'la paleta que se mide es la de ${tema.nombre}',
  );
}

/// Hay animaciones y cuentas regresivas que no terminan: se deja correr el
/// tiempo en pasos en vez de pumpAndSettle.
Future<void> _asentar(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _sinTextosMalos(WidgetTester tester, String donde) {
  final malos = textosConPocoContraste(tester);
  expect(malos, isEmpty, reason: '$donde:\n${malos.join('\n')}');
}

/// Desmonta la pantalla para que sus temporizadores no sigan vivos.
Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  for (final tema in catalogoTemas) {
    group(tema.nombre, () {
      testWidgets('iniciar sesión y su aviso de error', (tester) async {
        await _montar(tester, tema, const LoginScreen());
        _sinTextosMalos(tester, 'login');

        // Google sin aceptar el aviso: el aviso de error, sobre la terracota
        await tester.tap(find.text('Continuar con Google'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.text(LoginViewModel.faltaAviso), findsOneWidget);
        _sinTextosMalos(tester, 'aviso de error del login');
        await _desmontar(tester);
      });

      testWidgets('registro', (tester) async {
        await _montar(tester, tema, const RegisterScreen());
        _sinTextosMalos(tester, 'registro');
        await _desmontar(tester);
      });

      testWidgets('¿Olvidaste tu contraseña?', (tester) async {
        await _montar(tester, tema, const ForgotPasswordScreen());
        _sinTextosMalos(tester, 'olvidaste tu contraseña');
        await _desmontar(tester);
      });

      testWidgets('nueva contraseña', (tester) async {
        await _montar(tester, tema, const ResetPasswordScreen(email: 'ana@pier.mx'));
        _sinTextosMalos(tester, 'nueva contraseña');
        await _desmontar(tester);
      });

      testWidgets('verificar el correo', (tester) async {
        await _montar(tester, tema, const VerifyEmailScreen(email: 'ana@pier.mx'));
        _sinTextosMalos(tester, 'verificar el correo');
        await _desmontar(tester);
      });
    });
  }
}
