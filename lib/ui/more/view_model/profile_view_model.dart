// lib/ui/more/view_model/profile_view_model.dart
//
// Estado de «Mi Perfil» (MVVM, Fase 3): favoritos, pedidos recientes y
// «Volver a pedir». Cada lista tiene su propia carga; si el backend falla se
// queda vacía (la pantalla no muestra error, como antes). El carrito no se
// toca desde aquí: la vista pasa cómo agregar cada producto.
import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository.dart';
import 'package:pier_reposteria/domain/models/order_model.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';

/// Agrega al carrito: producto, cantidad, tamaño y temperatura (null si no
/// aplica o si el pedido llegó sin elegirla: el servidor la pregunta).
/// Termina en true si quedó agregado, false si falló y null si el cliente
/// cerró la hoja «¿Caliente o fría?» (no es una falla) (#395).
typedef AgregarAlCarrito = Future<bool?> Function(
  Product producto,
  int cantidad,
  String tamano,
  Temperatura? temperatura,
);

/// Cómo terminó «Volver a pedir».
/// [cancelado]: no se agregó nada porque el cliente cerró la hoja; no se
/// avisa como error.
enum ResultadoReorden {
  agregado,
  parcial,
  cancelado,
  sinProductos,
  ningunoAgregado,
  ocupado,
}

/// Cómo terminó «Volver a pedir» y cuántos productos distintos (renglones
/// del pedido, no piezas) se agregaron de cuántos (#395).
typedef ResumenReorden = ({
  ResultadoReorden resultado,
  int agregados,
  int total,
});

class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required FavoritosRepository favoritosRepo,
    required PedidosRepository pedidosRepo,
  })  : _favoritosRepo = favoritosRepo,
        _pedidosRepo = pedidosRepo;

  final FavoritosRepository _favoritosRepo;
  final PedidosRepository _pedidosRepo;
  bool _cerrado = false;

  List<Product> _favoritos = const [];
  List<Order> _pedidos = const [];
  bool _cargandoFavoritos = true;
  bool _cargandoPedidos = true;
  String? _reordenandoId;

  List<Product> get favoritos => _favoritos;
  List<Order> get pedidos => _pedidos;
  bool get cargandoFavoritos => _cargandoFavoritos;
  bool get cargandoPedidos => _cargandoPedidos;

  /// Id del pedido que se está reordenando (su botón muestra el indicador).
  String? get reordenandoId => _reordenandoId;

  /// Carga favoritos y pedidos a la vez; cada sección termina por su cuenta.
  Future<void> cargar() => Future.wait([_cargarFavoritos(), _cargarPedidos()]);

  Future<void> _cargarFavoritos() async {
    try {
      _favoritos = await _favoritosRepo.listarProductos();
    } on ApiException {
      // Sección vacía.
    }
    if (_cerrado) return;
    _cargandoFavoritos = false;
    notifyListeners();
  }

  Future<void> _cargarPedidos() async {
    try {
      _pedidos = await _pedidosRepo.listarMisPedidos();
    } on ApiException {
      // Sección vacía.
    }
    if (_cerrado) return;
    _cargandoPedidos = false;
    notifyListeners();
  }

  /// Vuelve a agregar los productos de un pedido con [agregar], con su
  /// tamaño (sin tamaño, 'chico') y su temperatura. Un renglón sin
  /// producto_id (ya no existe) cuenta en el total pero no se agrega.
  Future<ResumenReorden> reordenar(
    String pedidoId, {
    required AgregarAlCarrito agregar,
  }) async {
    if (pedidoId.isEmpty || _reordenandoId != null) {
      return (resultado: ResultadoReorden.ocupado, agregados: 0, total: 0);
    }
    _reordenandoId = pedidoId;
    notifyListeners();

    var items = const <OrderItem>[];
    try {
      items = await _pedidosRepo.itemsDelPedido(pedidoId);
    } on ApiException {
      // Se trata como pedido sin productos.
    }

    var agregados = 0;
    var cerradas = 0;
    if (!_cerrado) {
      for (final it in items) {
        final pid = it.productoId ?? '';
        if (pid.isEmpty) continue;
        final agrego = await agregar(
          Product(
            id: pid,
            nombre: it.nombre,
            precio: it.precioUnitario,
            imagenUrl: '',
            descripcion: '',
            categoria: '',
          ),
          it.cantidad,
          it.tamano ?? 'chico',
          it.temperatura,
        );
        if (agrego ?? false) {
          agregados++;
        } else if (agrego == null) {
          cerradas++;
        }
      }
    }

    if (!_cerrado) {
      _reordenandoId = null;
      notifyListeners();
    }
    final total = items.length;
    final fallidos = total - agregados - cerradas;
    final resultado = switch (agregados) {
      _ when items.isEmpty => ResultadoReorden.sinProductos,
      _ when agregados == total => ResultadoReorden.agregado,
      > 0 => ResultadoReorden.parcial,
      _ when fallidos == 0 => ResultadoReorden.cancelado,
      _ => ResultadoReorden.ningunoAgregado,
    };
    return (resultado: resultado, agregados: agregados, total: total);
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
