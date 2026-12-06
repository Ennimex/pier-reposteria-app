// lib/ui/core/state/tema_provider.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/colores_rol.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/utils/logger.dart';

/// Espejo del TemaProvider de la web (src/temas/TemaProvider.tsx): lee la
/// sección pública 'personalizacion' — modo_auto=true resuelve el tema por
/// calendario (temaPorFecha); si no, usa el tema_activo elegido por Dirección
/// en el panel — y aplica la paleta a AppColors. Refresca cada 60s, así el
/// tema de temporada cambia sin lanzar updates de la app.
///
/// El personal y el repartidor no siguen la temporada: con su sesión se
/// aplica la paleta fija de su rol, como `data-panel` en la web (#397).
class TemaProvider extends ChangeNotifier {
  final ConfiguracionRepository _repo;
  final AuthProvider? _auth;
  Timer? _timer;
  TemaPier _tema = temaNormal;
  bool _modoAuto = false;

  /// La paleta que muestra AppColors; al abrir la app, «Pier Clásico».
  PaletaPier _aplicada = temaNormal.colores;

  /// El tema de temporada, aunque la sesión lleve el color de su rol.
  TemaPier get tema => _tema;
  bool get modoAuto => _modoAuto;

  TemaProvider({required ConfiguracionRepository repo, AuthProvider? auth})
      : _repo = repo,
        _auth = auth {
    _auth?.addListener(_aplicar);
    // AppColors es global: al nacer se deja en la paleta que toca, aunque
    // otra instancia (otra prueba) la haya cambiado.
    _aplicar(forzar: true);
    resolverTema();
    _timer =
        Timer.periodic(const Duration(seconds: 60), (_) => resolverTema());
  }

  Future<void> resolverTema() async {
    var nuevo = temaNormal;
    var auto = false;
    try {
      final res = await _repo.seccion('personalizacion');
      if (res['success'] == true && res['config'] is Map) {
        final config = res['config'] as Map;
        auto = config['modo_auto'] == true || config['modo_auto'] == 'true';
        if (auto) {
          nuevo = temaPorFecha();
        } else if (config['tema_activo'] is String) {
          nuevo = temaPorId(
                  (config['tema_activo'] as String).replaceAll('"', '')) ??
              temaNormal;
        }
      }
    } catch (_) {
      // Sin conexión: se conserva el último tema aplicado (igual que la web)
      return;
    }
    _modoAuto = auto;
    if (nuevo.id != _tema.id) {
      _tema = nuevo;
      PierLog.info('🎨 Tema aplicado: ${nuevo.nombre} (auto: $auto)');
      _aplicar();
    }
  }

  /// La paleta del rol en sesión o, si no tiene panel propio (cliente o sin
  /// sesión), la de la temporada. Avisa solo si cambia.
  void _aplicar({bool forzar = false}) {
    final nueva = paletaDeRol(_auth?.rol) ?? _tema.colores;
    if (!forzar && identical(nueva, _aplicada)) return;
    _aplicada = nueva;
    AppColors.aplicarPaleta(nueva);
    notifyListeners();
  }

  @override
  void dispose() {
    _auth?.removeListener(_aplicar);
    _timer?.cancel();
    super.dispose();
  }
}
