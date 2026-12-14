// lib/ui/core/state/cart_provider.dart
//
// Carrito compartido de la app (catálogo, detalle, badge, checkout y la
// pantalla del carrito), confirmado con el backend vía CarritoRepository.
// Agregar no es optimista (#395): el renglón y el contador cambian solo
// cuando el servidor confirma; mientras tanto el producto está «agregando».
// Cambiar la cantidad y quitar sí se ven al instante y se revierten si el
// backend los rechaza. Cada acción devuelve el motivo del rechazo («Solo
// quedan 2 unidades») para que la vista lo muestre, o null si salió bien.
import 'package:flutter/material.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository.dart';
import 'package:pier_reposteria/domain/models/cart_item_model.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/utils/logger.dart';

class CartProvider with ChangeNotifier {
  CartProvider({required CarritoRepository repo, ComprasProvider? compras})
      : _repo = repo,
        _compras = compras;

  final CarritoRepository _repo;

  /// Si las compras están bloqueadas (2.6.2), [addItem] no manda nada al
  /// servidor y devuelve el aviso.
  final ComprasProvider? _compras;
  Map<String, CartItem> _items = {};

  /// Productos con un alta en camino al servidor (#395).
  final Set<String> _agregando = {};

  /// Lo que devuelve [addItem], sin llamar al servidor, si ya hay un alta en
  /// curso del mismo producto: dos POST se sumarían en el backend. La vista
  /// no lo muestra como error.
  static const String altaEnCurso = '\u0000alta-en-curso';

  /// true mientras se espera la respuesta del alta de [productoId]: su botón
  /// muestra que está cargando y no acepta otro toque.
  bool agregando(String productoId) => _agregando.contains(productoId);

  Map<String, CartItem> get items => {..._items};
  int get itemCount => _items.length;
  int get totalQuantity =>
      _items.values.fold(0, (sum, item) => sum + item.quantity);

  // ✅ Total con descuentos ya aplicados
  double get totalAmount =>
      _items.values.fold<double>(0, (sum, item) => sum + item.subtotal);

  // ✅ Total original sin descuentos (para mostrar tachado)
  double get totalOriginal =>
      _items.values.fold<double>(0, (sum, item) => sum + item.precioOriginal * item.quantity);

  // ✅ Ahorro total del carrito
  double get totalAhorro => totalOriginal - totalAmount;

  // ✅ Hay algún descuento activo en el carrito
  bool get tieneDescuentos =>
      _items.values.any((item) => item.tieneDescuento);

  // Verdadero si el producto está en el carrito en CUALQUIER tamaño.
  bool isInCart(String productId) =>
      _items.values.any((item) => item.id == productId);

  // ── Cargar carrito desde el backend ──────────────────────────────
  /// Trae las líneas del backend (precios ya con descuento). Si falla lanza
  /// ApiException y conserva lo que ya tenía.
  Future<void> cargarDesdeBackend() async {
    final lineas = await _repo.obtener();
    // Key por línea (producto + tamaño): chico y grande coexisten.
    _items = {for (final linea in lineas) linea.lineKey: linea};
    notifyListeners();
    PierLog.info('Carrito cargado: ${_items.length} items');
  }

  // ── Agregar al carrito (backend primero) ─────────────────────────
  /// Agrega [quantity] de [product] en [tamano] ('chico'|'grande') y, si es
  /// una bebida que se elige, en [temperatura]. Nada cambia hasta que el
  /// servidor confirma; entonces se recarga el carrito (precios y descuentos
  /// los pone el backend). Si el servidor pide elegir fría o caliente lanza
  /// [EligeTemperaturaException] sin tocar el carrito.
  Future<String?> addItem(
    Product product, {
    int quantity = 1,
    String tamano = 'chico',
    Temperatura? temperatura,
  }) async {
    if (_compras?.bloqueadas ?? false) return ComprasProvider.avisoCorto;
    if (!_agregando.add(product.id)) return altaEnCurso;
    PierLog.info('Agregando al carrito: ${product.nombre} '
        '($tamano${temperatura == null ? '' : ', ${temperatura.name}'} x$quantity)');
    notifyListeners();
    try {
      await _repo.agregar(
        productoId: int.tryParse(product.id) ?? product.id,
        cantidad: quantity,
        tamano: tamano,
        temperatura: temperatura,
      );
      // Recarga para traer el renglón con su carritoItemId y su precio; el
      // producto sigue «agregando» hasta que el carrito ya lo muestra.
      await _recargar();
      return null;
    } on EligeTemperaturaException {
      rethrow;
    } on ApiException catch (e) {
      PierLog.error('Error al agregar al carrito backend: ${e.message}');
      return e.message;
    } finally {
      _agregando.remove(product.id);
      notifyListeners();
    }
  }

  // ── Cambiar cantidad (local + backend) ───────────────────────────
  /// Deja la línea [lineKey] (item.lineKey: producto + tamaño) en [cantidad];
  /// menos de 1 la elimina. Si el backend la rechaza (stock) vuelve a la
  /// cantidad anterior.
  Future<String?> cambiarCantidad(String lineKey, int cantidad) async {
    final item = _items[lineKey];
    if (item == null) return null;
    if (cantidad < 1) return removeItem(lineKey);
    PierLog.info('Cambiando cantidad: $lineKey -> $cantidad');

    _items[lineKey] = item.copyWith(quantity: cantidad);
    notifyListeners();

    final itemId = item.carritoItemId;
    if (itemId == null) return null;
    try {
      await _repo.actualizarCantidad(itemId, cantidad);
      return null;
    } on ApiException catch (e) {
      if (_items.containsKey(lineKey)) {
        _items[lineKey] = item;
        notifyListeners();
      }
      return e.message;
    }
  }

  // ── Eliminar item (local + backend) ──────────────────────────────
  // [lineKey] es item.lineKey (producto + tamaño).
  Future<String?> removeItem(String lineKey) async {
    final item = _items[lineKey];
    if (item == null) return null;
    PierLog.info('Eliminando del carrito: $lineKey');

    _items.remove(lineKey);
    notifyListeners();

    final itemId = item.carritoItemId;
    if (itemId == null) return null;
    try {
      await _repo.eliminarItem(itemId);
      return null;
    } on ApiException catch (e) {
      _items[lineKey] = item;
      notifyListeners();
      return e.message;
    }
  }

  // ── Vaciar carrito (local + backend) ─────────────────────────────
  /// Si el backend no lo vacía, recarga lo que de verdad quedó.
  Future<String?> clearCart() async {
    PierLog.info('Vaciando carrito');
    _items = {};
    notifyListeners();
    try {
      await _repo.vaciar();
      return null;
    } on ApiException catch (e) {
      await _recargar();
      return e.message;
    }
  }

  // ── Limpiar solo en memoria (logout) ─────────────────────────────
  // A diferencia de clearCart, NO borra el carrito del backend: ahí debe
  // persistir para cuando el usuario vuelva a iniciar sesión. Solo se
  // deja de mostrar en el dispositivo.
  void limpiarLocal() {
    _items = {};
    notifyListeners();
  }

  /// Recarga sin fallar: si el backend no responde se queda lo que hay.
  Future<void> _recargar() async {
    try {
      await cargarDesdeBackend();
    } on ApiException catch (e) {
      PierLog.error('No se pudo recargar el carrito: ${e.message}');
    }
  }
}
