// lib/ui/core/state/compras_provider.dart
//
// Bloqueo de compras en producción (2.6.2): mientras el backend siga con las
// llaves de prueba de Stripe (pk_test_), la app publicada no debe dejar
// pedir ni pagar. GET /pagos/config (público, sin sesión) devuelve la llave
// pública: si empieza con pk_live_ las compras se abren; si empieza con
// pk_test_, viene vacía o el servidor no responde, quedan bloqueadas. Se
// revisa al abrir la app y cada vez que regresa a primer plano. En dev y
// staging no se bloquea nada: las pruebas con la tarjeta 4242 siguen igual.
//
// Lo que ya está en el carrito se conserva; solo no se puede agregar ni
// pagar. Las vistas observan `bloqueadas` para deshabilitar sus botones con
// «Próximamente» y mostrar la nota (AvisoComprasProximamente).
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

  /// Etiqueta de los botones bloqueados (también la lee TalkBack).
  static const String proximamente = 'Próximamente';

  /// Nota del detalle de producto y del carrito.
  static const String aviso =
      'Pronto podrás pedir y pagar desde la app. Mientras tanto, haz tu '
      'pedido en sucursal o escríbenos por WhatsApp';

  /// Lo que devuelve un alta si, aun así, algo intenta agregar o pagar.
  static const String avisoCorto = 'Pronto podrás pedir y pagar desde la app.';

  /// Con lo que se abre WhatsApp desde la nota.
  static const String mensajeWhatsApp = 'Hola, quiero hacer un pedido';

  final PagosRepository _pagos;
  final Ambiente _ambiente;
  AppLifecycleListener? _vigilante;
  Future<void>? _revision;

  /// En producción empieza bloqueado: solo una llave pk_live_ lo abre.
  bool _bloqueadas = true;

  /// true si la app corre en el sabor prod (sin --flavor ni AMBIENTE).
  bool get enProduccion => _ambiente == Ambiente.prod;

  /// true si no se puede agregar al carrito ni pagar.
  bool get bloqueadas => enProduccion && _bloqueadas;

  /// Al abrir la app: revisa una vez y vuelve a revisar cada vez que la app
  /// regresa a primer plano. Fuera de producción no hace nada.
  void iniciar() {
    if (!enProduccion) return;
    _vigilante ??= AppLifecycleListener(onResume: () => unawaited(revisar()));
    unawaited(revisar());
  }

  /// Pide la llave pública y decide. Si ya hay una revisión en camino,
  /// devuelve esa misma. No lanza: sin respuesta, las compras se bloquean.
  Future<void> revisar() {
    if (!enProduccion) return Future.value();
    return _revision ??= _revisar().whenComplete(() => _revision = null);
  }

  Future<void> _revisar() async {
    var abiertas = false;
    try {
      final respuesta = await _pagos.config();
      final llave = respuesta['publishableKey']?.toString() ?? '';
      abiertas = llave.startsWith(prefijoLlaveReal);
    } on Exception catch (e) {
      PierLog.error('No se pudo leer /pagos/config: $e');
      abiertas = false;
    }
    if (_bloqueadas == !abiertas) return;
    _bloqueadas = !abiertas;
    PierLog.info(abiertas
        ? 'Compras abiertas: la llave de Stripe es real'
        : 'Compras bloqueadas: llave de prueba o sin respuesta');
    notifyListeners();
  }

  @override
  void dispose() {
    _vigilante?.dispose();
    super.dispose();
  }
}
