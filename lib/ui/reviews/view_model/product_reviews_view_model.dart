// lib/ui/reviews/view_model/product_reviews_view_model.dart
//
// Estado de «Opiniones» de un producto (MVVM, Fase 3): las reseñas, el
// resumen (promedio y distribución), el filtro por estrellas, el orden y
// «útil». Si la carga falla la lista se queda como estaba (la pantalla no
// muestra error, como antes). La sesión la revisa la vista. «Reportar» y
// «Bloquear a este usuario» solo van en las de otros clientes (#328, #407):
// cada reseña dice quién la escribió (`usuario_id`). Las de los usuarios
// que bloqueó la cuenta no se cuentan ni se muestran, tampoco en el resumen.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/domain/models/resena_producto.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';
import 'package:pier_reposteria/ui/reviews/view_model/reporte_resena.dart';
import 'package:pier_reposteria/utils/logger.dart';

/// Orden de la lista; «recientes» respeta el del backend.
enum OrdenResenas { recientes, mejor, peor }

class ProductReviewsViewModel extends ChangeNotifier {
  ProductReviewsViewModel({
    required ResenasRepository repo,
    required String productoId,
    BloqueosRepository? bloqueosRepo,
  })  : _repo = repo,
        _productoId = productoId,
        _bloqueosRepo = bloqueosRepo {
    // Otra pantalla (el detalle, Usuarios bloqueados) cambió la lista
    _cambiosDeBloqueos = bloqueosRepo?.cambios.listen((cuenta) {
      if (cuenta == _usuarioSesion) unawaited(_cargarBloqueados());
    });
  }

  final ResenasRepository _repo;
  final String _productoId;

  /// Los usuarios que bloqueó la cuenta (#407); sin él no se ofrece
  /// bloquear ni se oculta nada.
  final BloqueosRepository? _bloqueosRepo;
  StreamSubscription<String>? _cambiosDeBloqueos;
  Set<String> _bloqueados = const {};
  bool _cerrado = false;

  List<ResenaProducto> _resenas = const [];
  bool _cargando = true;
  int _filtroEstrellas = 0;
  OrdenResenas _orden = OrdenResenas.recientes;
  final Set<String> _utiles = {};

  // Quién las ve: no se le ofrece reportar ni bloquear las suyas.
  bool _conSesion = false;
  String? _usuarioSesion;

  /// Las reseñas, sin las de los usuarios que bloqueó la cuenta (#407).
  List<ResenaProducto> get resenas => _bloqueados.isEmpty
      ? _resenas
      : _resenas.where((r) => !_bloqueados.contains(r.usuarioId)).toList();
  bool get cargando => _cargando;

  /// 0 = todas.
  int get filtroEstrellas => _filtroEstrellas;
  OrdenResenas get orden => _orden;

  /// ¿El cliente la marcó «útil»? Con sesión, también las de visitas
  /// anteriores (#42).
  bool esUtil(String id) => _utiles.contains(id);

  /// ¿Hay sesión? Sin ella, «Reportar» pide iniciarla.
  bool get conSesion => _conSesion;

  /// ¿Se ofrece «Reportar»? Solo en las de otros clientes (#328): sin
  /// sesión, todas; con sesión, las que no son suyas, y ninguna si no se
  /// sabe quién la escribió.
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
      _repo.reportar(resena.id, motivo: motivo, detalle: detalle);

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

  double get promedio {
    final visibles = resenas;
    return visibles.isEmpty
        ? 0
        : visibles.fold<double>(0, (s, r) => s + r.rating) / visibles.length;
  }

  /// Cuántas reseñas hay de 5, 4, 3, 2 y 1 estrellas.
  Map<int, int> get distribucion {
    final dist = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    for (final r in resenas) {
      final e = r.estrellas;
      if (dist.containsKey(e)) dist[e] = dist[e]! + 1;
    }
    return dist;
  }

  /// Las del filtro, en el orden elegido.
  List<ResenaProducto> get filtradas {
    final visibles = resenas;
    final lista = _filtroEstrellas == 0
        ? [...visibles]
        : visibles.where((r) => r.estrellas == _filtroEstrellas).toList();
    switch (_orden) {
      case OrdenResenas.mejor:
        lista.sort((a, b) => b.rating.compareTo(a.rating));
      case OrdenResenas.peor:
        lista.sort((a, b) => a.rating.compareTo(b.rating));
      case OrdenResenas.recientes:
        break;
    }
    return lista;
  }

  /// Carga las reseñas y, con sesión, cuáles ya marcó «útil» el cliente
  /// (#42): sin eso el voto se veía apagado al volver a abrir. [usuarioId]
  /// es el del cliente con sesión: con él se sabe cuáles son suyas y qué
  /// usuarios bloqueó (#407).
  Future<void> cargar({bool conSesion = false, String? usuarioId}) async {
    _cargando = true;
    notifyListeners();
    try {
      _resenas = await _repo.listarDeProducto(_productoId);
      PierLog.info('✅ Reseñas cargadas: ${_resenas.length}');
    } on ApiException catch (e) {
      PierLog.error('Error al cargar reseñas: ${e.message}');
    }
    _conSesion = conSesion;
    _usuarioSesion = conSesion ? usuarioId : null;
    await Future.wait([
      if (conSesion) _cargarUtiles(),
      _cargarBloqueados(),
    ]);
    if (_cerrado) return;
    _cargando = false;
    notifyListeners();
  }

  Future<void> _cargarUtiles() async {
    try {
      final marcadas = await _repo.misUtiles(_productoId);
      _utiles
        ..clear()
        ..addAll(marcadas);
    } on ApiException catch (e) {
      PierLog.error('Error al cargar tus reseñas útiles: ${e.message}');
    }
  }

  void filtrar(int estrellas) {
    _filtroEstrellas = estrellas;
    notifyListeners();
  }

  void ordenar(OrdenResenas orden) {
    _orden = orden;
    notifyListeners();
  }

  /// Marca o desmarca «útil» al instante y lo confirma con el backend. El
  /// backend alterna por su cuenta: si ya estaba marcada de otra visita, la
  /// quita, y aquí se ajusta a lo que responda. Si falla, se revierte y
  /// devuelve el motivo para que la vista lo muestre (p. ej. «No puedes
  /// marcar como útil tu propia opinión», #42).
  Future<String?> alternarUtil(String id) async {
    final i = _resenas.indexWhere((r) => r.id == id);
    if (i == -1) return null;
    final base = _resenas[i].utilCount;
    final marcada = _utiles.contains(id);
    _aplicar(id, marcada: !marcada, conteo: base + (marcada ? -1 : 1));

    try {
      final quedo = await _repo.alternarUtil(id);
      if (_cerrado) return null;
      if (quedo == marcada) {
        // El backend sabía algo que la app no (p. ej. ya la había marcado
        // en otra visita): el conteo real es el de antes ± 1.
        _aplicar(id, marcada: quedo, conteo: base + (quedo ? 1 : -1));
      }
      PierLog.info('Like ${quedo ? 'agregado' : 'removido'} en reseña $id');
      return null;
    } on ApiException catch (e) {
      PierLog.error('Error al dar like a reseña $id');
      if (!_cerrado) _aplicar(id, marcada: marcada, conteo: base);
      return e.message;
    }
  }

  void _aplicar(String id, {required bool marcada, required int conteo}) {
    if (marcada) {
      _utiles.add(id);
    } else {
      _utiles.remove(id);
    }
    _resenas = _resenas
        .map((r) =>
            r.id == id ? r.copyWith(utilCount: conteo < 0 ? 0 : conteo) : r)
        .toList();
    notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    unawaited(_cambiosDeBloqueos?.cancel());
    super.dispose();
  }
}
