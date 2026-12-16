// lib/ui/products/view_model/product_detail_view_model.dart
//
// Estado del detalle de un producto (MVVM, Fase 4): galería y reseñas del
// backend, corazón de favorito (optimista), "útil" de cada reseña
// (optimista), recomendaciones por co-compra, tamaño y cantidad elegidos, y
// "Avísame" de los agotados. Precios con descuento y carrito siguen en sus
// providers globales; la vista decide si manda a iniciar sesión. En las
// reseñas de otros clientes, «Reportar» y «Bloquear a este usuario»; las de
// los bloqueados por la cuenta no se muestran (#407).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/config/business_info.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository.dart';
import 'package:pier_reposteria/data/repositories/demanda_repository.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository.dart';
import 'package:pier_reposteria/data/repositories/productos_repository.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/domain/models/resena_producto.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';
import 'package:pier_reposteria/ui/reviews/view_model/reporte_resena.dart';
import 'package:pier_reposteria/utils/logger.dart';

class ProductDetailViewModel extends ChangeNotifier {
  ProductDetailViewModel({
    required this.producto,
    required ProductosRepository productosRepo,
    required FavoritosRepository favoritosRepo,
    required ResenasRepository resenasRepo,
    required DemandaRepository demandaRepo,
    BloqueosRepository? bloqueosRepo,
    bool esFavorito = false,
  })  : _productosRepo = productosRepo,
        _bloqueosRepo = bloqueosRepo,
        _favoritosRepo = favoritosRepo,
        _resenasRepo = resenasRepo,
        _demandaRepo = demandaRepo,
        _imagenes = producto.imagenes.isNotEmpty
            ? producto.imagenes
            : [producto.imagenUrl],
        _totalResenas = producto.totalResenas,
        _rating = producto.rating,
        _pideTemperatura = producto.opcionTemperatura,
        _frioChico = producto.precioFrioChico,
        _frioGrande = producto.precioFrioGrande,
        _esFavorito = esFavorito {
    _cambiosDeFavoritos = favoritosRepo.cambios.listen(_alCambiarFavorito);
    // Otra pantalla (Opiniones, Usuarios bloqueados) cambió la lista
    _cambiosDeBloqueos = bloqueosRepo?.cambios.listen((cuenta) {
      if (cuenta == _usuarioSesion) unawaited(_cargarBloqueados());
    });
  }

  /// Etiquetas del selector (el backend no tiene porciones por tamaño).
  static const List<String> tamanos = ['Chico', 'Grande'];

  /// Tope de piezas por producto desde el detalle.
  static const int cantidadMaxima = 10;

  final Product producto;
  final ProductosRepository _productosRepo;
  final FavoritosRepository _favoritosRepo;
  final ResenasRepository _resenasRepo;
  final DemandaRepository _demandaRepo;

  /// Los usuarios que bloqueó la cuenta (#407); sin él no se ofrece
  /// bloquear ni se oculta nada.
  final BloqueosRepository? _bloqueosRepo;
  StreamSubscription<String>? _cambiosDeBloqueos;
  Set<String> _bloqueados = const {};
  bool _cerrado = false;

  // Quién ve el detalle, para no ofrecerle reportar ni bloquear su propia
  // reseña (#328) y para leer su lista de bloqueados (#407).
  bool _conSesion = false;
  String? _usuarioSesion;

  List<String> _imagenes;
  List<ResenaProducto> _resenas = const [];
  bool _cargandoResenas = true;
  int _totalResenas;
  double _rating;
  // Lo que sabía quien abrió el detalle (el catálogo, favoritos) hasta que
  // conteste el servidor; si no contesta (sin red), se queda (#275).
  bool _esFavorito;
  // Este mismo producto pudo cambiar en otra pantalla, p. ej. en otro
  // detalle abierto desde las recomendaciones (#308).
  late final StreamSubscription<CambioFavorito> _cambiosDeFavoritos;
  List<Product> _recomendaciones = const [];

  // Bebida fría o caliente (#395): lo dice el producto o, si llegó de una
  // lista que no lo trae (favoritos, Novedades), el detalle al cargar.
  bool _pideTemperatura;
  double? _frioChico;
  double? _frioGrande;
  Temperatura? _temperatura;
  int _cantidad = 1;
  int _tamano = 0;
  final Set<String> _utilesEnCurso = {};

  List<String> get imagenes => _imagenes;
  /// Las reseñas, sin las de los usuarios que bloqueó la cuenta (#407).
  List<ResenaProducto> get resenas => _bloqueados.isEmpty
      ? _resenas
      : _resenas.where((r) => !_bloqueados.contains(r.usuarioId)).toList();
  bool get cargandoResenas => _cargandoResenas;
  int get totalResenas => _totalResenas;
  double get rating => _rating;
  bool get esFavorito => _esFavorito;
  List<Product> get recomendaciones => _recomendaciones;
  int get cantidad => _cantidad;

  /// 0 = Chico, 1 = Grande.
  int get tamano => _tamano;

  /// La bebida se sirve fría o caliente y el cliente elige (#395).
  bool get pideTemperatura => _pideTemperatura;

  /// La elegida; null al entrar: no viene nada elegido.
  Temperatura? get temperatura => _temperatura;

  /// Solo hay selector de tamaño si el producto tiene precio grande.
  bool get tieneTamanos => producto.precioGrande != null;

  /// Precio sin descuento del tamaño [indice] (grande estimado si falta).
  double precioDeTamano(int indice) => indice == 0
      ? producto.precio
      : (producto.precioGrande ?? producto.precio * 1.4);

  /// Precio de lista (sin descuento) del tamaño [tamano] en [temperatura],
  /// como el backend: la fría cuesta su precio frío si lo tiene.
  double precioDe({required int tamano, Temperatura? temperatura}) =>
      precioDeLista(
        chico: producto.precio,
        grande: precioDeTamano(1),
        esGrande: tamano == 1,
        opcionTemperatura: _pideTemperatura,
        frioChico: _frioChico,
        frioGrande: _frioGrande,
        temperatura: temperatura,
      );

  /// Precio sin descuento del tamaño y la temperatura elegidos.
  double get precioBase => precioDe(tamano: _tamano, temperatura: _temperatura);

  /// Caliente y fría con su precio de lista en el tamaño elegido, para la
  /// hoja «¿Caliente o fría?».
  List<OpcionTemperatura> get opcionesTemperatura => [
        for (final t in Temperatura.values)
          OpcionTemperatura(t, precioDe(tamano: _tamano, temperatura: t)),
      ];

  /// Página pública del producto en la web: se abre sin sesión (#343).
  String get enlaceWeb =>
      '${BusinessInfo.sitioWeb}/producto/${Uri.encodeComponent(producto.id)}';

  /// Lo que se manda al compartir (con foto o sin ella): nombre, precio y el
  /// enlace al producto, para que quien lo recibe pueda abrirlo (#343).
  String get textoParaCompartir =>
      '¡Mira este delicioso producto!\n\n'
      '${producto.nombre} por solo \$${producto.precio.toStringAsFixed(2)}\n\n'
      'Encuéntralo en ${BusinessInfo.marca}: $enlaceWeb';

  /// Como lo espera el carrito: 'chico' o 'grande'.
  String get tamanoParaCarrito => _tamano == 1 ? 'grande' : 'chico';

  // ── Carga ────────────────────────────────────────────────────────────────

  /// [usuarioId] es el del cliente con sesión: con él se sabe cuáles
  /// reseñas son suyas (#328).
  Future<void> cargar({required bool autenticado, String? usuarioId}) {
    _conSesion = autenticado;
    _usuarioSesion = usuarioId;
    return Future.wait([
      cargarDetalle(),
      cargarFavorito(autenticado: autenticado),
      cargarRecomendaciones(),
      _cargarBloqueados(),
    ]);
  }

  /// ¿Hay sesión? Sin ella, «Reportar» pide iniciarla.
  bool get conSesion => _conSesion;

  /// ¿Se ofrece «Reportar»? Solo en las de otros clientes (#328).
  bool puedeReportar(ResenaProducto resena) => ReporteResena.esDeOtroCliente(
        autorId: resena.usuarioId,
        conSesion: _conSesion,
        usuarioSesion: _usuarioSesion,
      );

  /// Reporta [resena] (#407). Lanza YaReportadoException si ya la había
  /// reportado y ApiException si no se pudo; la hoja lo muestra.
  Future<void> reportar(
    ResenaProducto resena,
    MotivoReporte motivo,
    String? detalle,
  ) =>
      _resenasRepo.reportar(resena.id, motivo: motivo, detalle: detalle);

  /// ¿Se ofrece «Bloquear a este usuario»? Con sesión y solo en las de
  /// otros clientes que dicen quién las escribió (#407).
  bool puedeBloquear(ResenaProducto resena) =>
      _bloqueosRepo != null &&
      ReporteResena.sePuedeBloquear(
        autorId: resena.usuarioId,
        conSesion: _conSesion,
        usuarioSesion: _usuarioSesion,
      );

  /// Bloquea al autor de [resena]: sus reseñas dejan de verse aquí y en
  /// las demás pantallas abiertas (#407).
  Future<void> bloquear(ResenaProducto resena) async {
    final repo = _bloqueosRepo;
    final cuenta = _usuarioSesion;
    if (repo == null || cuenta == null || !puedeBloquear(resena)) return;
    _bloqueados = {..._bloqueados, resena.usuarioId};
    notifyListeners();
    await repo.bloquear(
      cuenta,
      UsuarioBloqueado(
        id: resena.usuarioId,
        nombre: resena.autor,
        desde: DateTime.now(),
      ),
    );
  }

  /// La lista de bloqueados de la cuenta con sesión; vacía sin sesión.
  Future<void> _cargarBloqueados() async {
    final repo = _bloqueosRepo;
    final cuenta = _usuarioSesion;
    final ids = repo == null || !_conSesion || cuenta == null
        ? const <String>{}
        : {for (final u in await repo.bloqueados(cuenta)) u.id};
    if (_cerrado) return;
    _bloqueados = ids;
    notifyListeners();
  }

  /// Galería, reseñas, total y promedio. También al volver de escribir o de
  /// ver todas las reseñas.
  Future<void> cargarDetalle() async {
    PierLog.info('Cargando detalle: ${producto.id}');
    try {
      final detalle = await _productosRepo.detalleDelProducto(producto.id);
      if (_cerrado) return;
      PierLog.info('✅ ${detalle.resenas.length} reseñas cargadas');
      _resenas = detalle.resenas;
      _totalResenas = detalle.totalResenas;
      _rating = detalle.rating;
      if (detalle.imagenes.isNotEmpty) _imagenes = detalle.imagenes;
      if (detalle.opcionTemperatura) {
        _pideTemperatura = true;
        _frioChico = detalle.precioFrioChico;
        _frioGrande = detalle.precioFrioGrande;
      }
    } on ApiException {
      PierLog.error('No se pudo cargar detalle de ${producto.id}');
      if (_cerrado) return;
    }
    _cargandoResenas = false;
    notifyListeners();
  }

  /// Pregunta si el producto es favorito. Si falla (sin red), el corazón
  /// conserva lo último que se supo (#275).
  Future<void> cargarFavorito({required bool autenticado}) async {
    if (!autenticado) return;
    try {
      final ids = await _favoritosRepo.listarIds();
      if (_cerrado) return;
      _esFavorito = ids.contains(producto.id);
      notifyListeners();
    } on ApiException catch (e) {
      PierLog.error('Error al cargar favorito: ${e.message}');
    }
  }

  void _alCambiarFavorito(CambioFavorito cambio) {
    if (_cerrado ||
        cambio.productoId != producto.id ||
        cambio.favorito == _esFavorito) {
      return;
    }
    _esFavorito = cambio.favorito;
    notifyListeners();
  }

  /// Otros clientes también pidieron (sin el producto actual).
  Future<void> cargarRecomendaciones() async {
    try {
      final lista = await _productosRepo.recomendacionesDe(producto.id);
      if (_cerrado) return;
      _recomendaciones = lista.where((p) => p.id != producto.id).toList();
      PierLog.info('✅ ${_recomendaciones.length} recomendaciones cargadas');
      notifyListeners();
    } on ApiException catch (e) {
      PierLog.debug('Sin recomendaciones: ${e.message}');
    }
  }

  // ── Acciones del cliente ─────────────────────────────────────────────────

  /// Pone o quita el corazón al instante y lo confirma con el backend; si
  /// falla lo regresa y devuelve el mensaje de error (null = todo bien).
  Future<String?> alternarFavorito() async {
    final yaEsFav = _esFavorito;
    _esFavorito = !yaEsFav;
    notifyListeners();
    try {
      if (yaEsFav) {
        await _favoritosRepo.quitarFavorito(producto.id);
      } else {
        await _favoritosRepo.agregarFavorito(producto.id);
      }
      PierLog.info('Favorito ${yaEsFav ? 'removido' : 'agregado'}');
      return null;
    } on ApiException catch (e) {
      PierLog.error('Error al actualizar favorito: ${e.message}');
      if (!_cerrado) {
        _esFavorito = yaEsFav;
        notifyListeners();
      }
      return e.message;
    }
  }

  /// Marca o desmarca "útil" una reseña al instante; si el backend falla la
  /// regresa y devuelve su mensaje. Ignora toques mientras va la anterior.
  Future<String?> alternarUtil(String resenaId) async {
    final i = _resenas.indexWhere((r) => r.id == resenaId);
    if (i == -1 || resenaId.isEmpty || !_utilesEnCurso.add(resenaId)) {
      return null;
    }
    final antes = _resenas[i];
    _ponerResena(antes.copyWith(
      marcadaUtil: !antes.marcadaUtil,
      utilCount: antes.utilCount + (antes.marcadaUtil ? -1 : 1),
    ));
    try {
      await _resenasRepo.alternarUtil(resenaId);
      PierLog.info('Like ${antes.marcadaUtil ? 'removido' : 'agregado'} '
          '— reseña $resenaId');
      return null;
    } on ApiException catch (e) {
      PierLog.error('Error al dar like a reseña $resenaId');
      if (!_cerrado) _ponerResena(antes);
      return e.message;
    } finally {
      _utilesEnCurso.remove(resenaId);
    }
  }

  void _ponerResena(ResenaProducto resena) {
    _resenas =
        _resenas.map((r) => r.id == resena.id ? resena : r).toList();
    notifyListeners();
  }

  void elegirTamano(int indice) {
    _tamano = indice;
    notifyListeners();
  }

  void elegirTemperatura(Temperatura temperatura) {
    _temperatura = temperatura;
    notifyListeners();
  }

  void sumarPieza() {
    if (_cantidad >= cantidadMaxima) return;
    _cantidad++;
    notifyListeners();
  }

  void quitarPieza() {
    if (_cantidad <= 1) return;
    _cantidad--;
    notifyListeners();
  }

  /// "Avísame": registra el interés en el agotado (no bloquea ni falla).
  void avisarme() => _demandaRepo.registrarClicAgotado(producto.id);

  @override
  void dispose() {
    _cerrado = true;
    unawaited(_cambiosDeFavoritos.cancel());
    unawaited(_cambiosDeBloqueos?.cancel());
    super.dispose();
  }
}
