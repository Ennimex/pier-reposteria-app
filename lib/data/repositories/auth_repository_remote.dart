// lib/data/repositories/auth_repository_remote.dart
//
// Implementación HTTP de AuthRepository. Recibe el ApiClient por constructor:
// en la app, el ApiService único de lib/config/dependencies.dart; en
// pruebas, FakeApiClient (test/fakes/). Conserva token y usuario en
// StorageService y cierra la sesión de Google. En un iPhone sin el cliente
// OAuth de Google (docs/APP_STORE.md) no abre el selector: avisa.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/app_version.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/auth_repository.dart';
import 'package:pier_reposteria/data/services/api_client.dart';
import 'package:pier_reposteria/data/services/configuracion_ios.dart';
import 'package:pier_reposteria/data/services/preferencias_service.dart';
import 'package:pier_reposteria/data/services/storage_service.dart';
import 'package:pier_reposteria/utils/logger.dart';

/// Implementación de [AuthRepository] contra el backend vía [ApiClient].
class AuthRepositoryRemote implements AuthRepository {
  /// [google] e [ios] solo se pasan en pruebas (dobles del selector de
  /// cuentas y del Info.plist de iOS).
  AuthRepositoryRemote({
    required ApiClient api,
    GoogleSignIn? google,
    ConfiguracionIos? ios,
  })  : _api = api,
        _googleSignIn = google ?? GoogleSignIn(),
        _ios = ios ?? const ConfiguracionIosNativa();

  /// Aviso de «Continuar con Google» en un iPhone que todavía no tiene el
  /// cliente OAuth de Google en su Info.plist (docs/APP_STORE.md).
  static const googleEnIphonePendiente =
      'El inicio con Google en iPhone todavía no está disponible. '
      'Entra con tu correo y contraseña.';

  final ApiClient _api;
  final StorageService _storage = StorageService();
  final PreferenciasService _preferencias = PreferenciasService();
  final GoogleSignIn _googleSignIn;
  final ConfiguracionIos _ios;

  @override
  Future<void> registrar({
    required String nombre,
    required String apellido,
    required String email,
    required String telefono,
    required String password,
  }) async {
    final result = await _api.post(ApiConstants.register, {
      'nombre': nombre,
      'apellido': apellido,
      'email': email,
      'telefono': telefono,
      'password': password,
    });
    _exigirExito(result, 'Error al registrar');
  }

  @override
  Future<void> aceptarAvisoDePrivacidad({required String via}) =>
      _preferencias.guardarAceptacionPrivacidad(AceptacionPrivacidad(
        fecha: DateTime.now(),
        versionApp: AppVersion.full,
        via: via,
      ));

  @override
  Future<Map<String, dynamic>> verificarEmail({
    required String email,
    required String codigo,
  }) async {
    final result = await _api.post(ApiConstants.verifyEmail, {
      'email': email,
      'codigo': codigo,
    });
    return _guardarSesion(result, 'Código inválido o expirado');
  }

  @override
  Future<String> reenviarCodigo(String email) async {
    final result =
        await _api.post(ApiConstants.resendVerification, {'email': email});
    _exigirExito(result, 'No se pudo reenviar el código');
    return result['message']?.toString() ?? 'Código reenviado';
  }

  @override
  Future<Map<String, dynamic>> iniciarSesion({
    required String email,
    required String password,
  }) async {
    final result = await _api.post(ApiConstants.login, {
      'email': email,
      'password': password,
    });
    return _guardarSesion(result, 'Error al iniciar sesión');
  }

  @override
  Future<Map<String, dynamic>?> iniciarSesionConGoogle() async {
    // Google Sign-In solo disponible en mobile
    if (kIsWeb) {
      throw const ApiException('Google Sign-In no disponible en web');
    }
    // Sin GIDClientID en Info.plist, el SDK de Google cierra la app en
    // iOS: se avisa antes de llamarlo.
    if (!await _ios.googleListo()) {
      throw const ApiException(googleEnIphonePendiente);
    }

    final Map<String, dynamic> result;
    try {
      // Cerrar sesión previa de Google para forzar selector de cuenta
      await _googleSignIn.signOut();

      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null; // el usuario canceló

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null) {
        throw const ApiException('No se pudo obtener el token de Google');
      }

      // Enviar idToken al backend
      result = await _api.post(ApiConstants.googleMobile, {
        'idToken': idToken,
      });
    } on ApiException {
      rethrow;
    } on Object catch (e) {
      PierLog.error('Error al iniciar sesión con Google: $e');
      throw ApiException('Error al iniciar sesión con Google: $e');
    }
    return _guardarSesion(result, 'Error al iniciar sesión con Google');
  }

  @override
  Future<void> logout() async {
    try {
      await _api.postAuth(ApiConstants.logout, {});
    } on Object catch (e) {
      PierLog.error('Error cerrando sesión en backend: $e');
      // Si falla el backend, igual limpiamos local
    }
    await cerrarSesionLocal();
  }

  @override
  Future<void> cerrarSesionLocal() async {
    try {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
    } on Object catch (e) {
      PierLog.error('Error cerrando la sesión de Google: $e');
    } finally {
      await _storage.clearAll();
    }
  }

  @override
  Future<void> guardarUsuario(Map<String, dynamic> usuario) =>
      _storage.saveUser(jsonEncode(usuario));

  @override
  Future<Map<String, dynamic>> getProfile() async {
    final result = await _api.getAuth(ApiConstants.profile);
    if (result['success'] == true && result['user'] != null) {
      await _storage.saveUser(jsonEncode(result['user']));
    }
    return result;
  }

  @override
  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    final result = await _api.putAuth(ApiConstants.updateProfile, data);
    if (result['success'] == true && result['user'] != null) {
      await _storage.saveUser(jsonEncode(result['user']));
    }
    return result;
  }

  @override
  Future<void> solicitarRestablecimiento(String email) async {
    final result =
        await _api.post(ApiConstants.requestPasswordReset, {'email': email});
    _exigirExito(result, 'No se pudo enviar el correo');
  }

  @override
  Future<void> restablecerPassword({
    required String email,
    required String codigo,
    required String nuevaPassword,
  }) async {
    final result = await _api.post(ApiConstants.resetPassword, {
      'email': email,
      'codigo': codigo,
      'nuevaPassword': nuevaPassword,
    });
    _exigirExito(result, 'Código inválido o expirado');
  }

  @override
  Stream<void> get sesionExpirada => _api.sesionExpirada;

  @override
  Future<bool> isAuthenticated() async {
    return _storage.isAuthenticated();
  }

  @override
  Future<Map<String, dynamic>?> getCurrentUser() async {
    final userStr = await _storage.getUser();
    if (userStr == null) return null;
    return jsonDecode(userStr) as Map<String, dynamic>;
  }

  /// Lanza [ApiException] si el backend no respondió `success: true`.
  static void _exigirExito(Map<String, dynamic> result, String porDefecto) {
    if (result['success'] != true) {
      throw ApiException(result['message']?.toString() ?? porDefecto);
    }
  }

  /// Respuesta que abre sesión: guarda token y usuario, y devuelve el usuario.
  Future<Map<String, dynamic>> _guardarSesion(
    Map<String, dynamic> result,
    String porDefecto,
  ) async {
    _exigirExito(result, porDefecto);
    final user = result['user'];
    if (user is! Map) throw ApiException(porDefecto);
    final usuario = Map<String, dynamic>.from(user);
    if (result['token'] != null) {
      await _storage.saveToken(result['token']);
      await _storage.saveUser(jsonEncode(usuario));
    }
    return usuario;
  }
}
