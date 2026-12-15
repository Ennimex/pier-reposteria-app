// lib/ui/core/state/compras_provider.dart
//
// Pago bloqueado en producción: mientras el backend siga con las llaves de
// prueba de Stripe (pk_test_), la app publicada no debe cobrar. GET
// /pagos/config (público, sin sesión) devuelve la llave pública: si empieza
// con pk_live_ el pago se abre; si empieza con pk_test_, viene vacía o el
// servidor no responde, queda bloqueado. Se revisa al abrir la app y cada vez
// que regresa a primer plano. En dev y staging no se bloquea nada: las
// pruebas con la tarjeta 4242 siguen igual.
//
// Desde la 2.6.3 solo se bloquea el pago: agregar al carrito, la hoja
// «¿Caliente o fría?», Favoritos, Novedades y «Reordenar» funcionan como
// siempre (en la 2.6.2 también se bloqueaban). Lo que ya está en el carrito
// se conserva. Las vistas observan `pagoBloqueado` para deshabilitar
// «Proceder al Pago» con «Próximamente», cerrar el checkout y su ruta, y
// mostrar la nota (AvisoPagoProximamente).
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/pagos_repository.dart';
import 'package:pier_reposteria/utils/logger.dart';

class ComprasProvider extends ChangeNotifier {
  ComprasProvider({required PagosRepository pagos, Ambiente? ambiente})
      : _pagos = pagos,
        _ambiente = ambiente ?? ApiConstants.ambiente;

  /// Prefijo de la llave pública real de Stripe; cualquier otra bloquea.
  static const String prefijoLlaveReal = 'pk_live_';

  /// Etiqueta del botón de pagar bloqueado (también la lee TalkBack).
  static const String proximamente = 'Próximamente';

  /// Nota del detalle de producto, del carrito y del checkout.
  static const String aviso =
      'Pronto podrás pagar desde la app. Mientras tanto, haz tu pedido en '
      'sucursal o escríbenos por WhatsApp.';

  /// Con lo que se abre WhatsApp desde la nota.
  static const String mensajeWhatsApp = 'Hola, quiero hacer un pedido';

  final PagosRepository _pagos;
  final Ambiente _ambiente;
  AppLifecycleListener? _vigilante;
  Future<void>? _revision;

  /// En producción empieza bloqueado: solo una llave pk_live_ lo abre.
  bool _bloqueado = true;

  /// true si la app corre en el sabor prod (sin --flavor ni AMBIENTE).
  bool get enProduccion => _ambiente == Ambiente.prod;

  /// true si no se puede pagar (agregar al carrito sí se puede).
  bool get pagoBloqueado => enProduccion && _bloqueado;

  /// Al abrir la app: revisa una vez y vuelve a revisar cada vez que la app
  /// regresa a primer plano. Fuera de producción no hace nada.
  void iniciar() {
    if (!enProduccion) return;
    _vigilante ??= AppLifecycleListener(onResume: () => unawaited(revisar()));
    unawaited(revisar());
  }

  /// Pide la llave pública y decide. Si ya hay una revisión en camino,
  /// devuelve esa misma. No lanza: sin respuesta, el pago se bloquea.
  Future<void> revisar() {
    if (!enProduccion) return Future.value();
    return _revision ??= _revisar().whenComplete(() => _revision = null);
  }

  Future<void> _revisar() async {
    var abierto = false;
    try {
      final respuesta = await _pagos.config();
      final llave = respuesta['publishableKey']?.toString() ?? '';
      abierto = llave.startsWith(prefijoLlaveReal);
    } on Exception catch (e) {
      PierLog.error('No se pudo leer /pagos/config: $e');
      abierto = false;
    }
    if (_bloqueado == !abierto) return;
    _bloqueado = !abierto;
    PierLog.info(abierto
        ? 'Pago abierto: la llave de Stripe es real'
        : 'Pago bloqueado: llave de prueba o sin respuesta');
    notifyListeners();
  }

  @override
  void dispose() {
    _vigilante?.dispose();
    super.dispose();
  }
}
