// lib/ui/checkout/view_model/direccion_form_view_model.dart
//
// Estado del formulario "Nueva / Editar dirección" del checkout (MVVM, Fase
// 4): colonias con cobertura y su tarifa, la elegida y el guardado. Los
// textos viven en los controladores de la vista. «Usar mi ubicación actual»
// (#227) lee la posición, pide la dirección al geocodificador del teléfono y
// la propone en la tarjeta «¿Entregamos aquí?». Las coordenadas se guardan
// siempre que se consiguieron, para que el repartidor llegue al punto exacto.
import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/config/monitoreo.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/direcciones_repository.dart';
import 'package:pier_reposteria/data/services/geocodificador_service.dart';
import 'package:pier_reposteria/data/services/ubicacion_service.dart';
import 'package:pier_reposteria/domain/models/direccion_model.dart';
import 'package:pier_reposteria/domain/models/zona_colonia.dart';
import 'package:pier_reposteria/utils/logger.dart';

/// Qué muestra la hoja.
enum VistaDireccion {
  /// El formulario, con «Usar mi ubicación actual» arriba.
  formulario,

  /// La tarjeta «¿Entregamos aquí?» con lo que leyó el teléfono.
  tarjeta,
}

/// Como coloniaNormalizadaSql del backend (utils/validacionCliente.js):
/// minúsculas, sin acentos (áéíóúüñ) y con un solo espacio entre palabras.
String normalizarColonia(String colonia) {
  const con = 'áéíóúüñ';
  const sin = 'aeiouun';
  final texto = StringBuffer();
  for (final letra in colonia.trim().toLowerCase().split('')) {
    final i = con.indexOf(letra);
    texto.write(i < 0 ? letra : sin[i]);
  }
  return texto.toString().replaceAll(RegExp(r'\s+'), ' ');
}

class DireccionFormViewModel extends ChangeNotifier {
  DireccionFormViewModel({
    required DireccionesRepository repo,
    this.editar,
    Ubicador ubicador = const UbicadorDelTelefono(),
    Geocodificador geocodificador = const GeocodificadorDelTelefono(),
    MonitorDeUbicacion monitor = const MonitorDeUbicacionSentry(),
  })  : _repo = repo,
        _ubicador = ubicador,
        _geocodificador = geocodificador,
        _monitor = monitor;

  /// Valor de la lista de colonias para «Mi colonia no está en la lista».
  static const coloniaFueraDeLista = '__fuera_de_lista__';

  /// Aviso cuando la tarjeta pide el número y no se escribió.
  static const faltaNumero = 'Escribe el número de la casa o del edificio.';

  final DireccionesRepository _repo;
  final Ubicador _ubicador;
  final Geocodificador _geocodificador;
  final MonitorDeUbicacion _monitor;

  /// La dirección que se edita (null = nueva).
  final DireccionCliente? editar;
  bool _cerrado = false;

  List<ZonaColonia> _colonias = const [];
  Future<void>? _cargaColonias;
  String? _colonia;
  bool _cargandoColonias = true;
  bool _guardando = false;
  bool _ubicando = false;
  EstadoUbicacion? _estadoUbicacion;
  EstadoGeocodificacion? _estadoDireccion;
  DireccionDetectada? _detectada;
  double? _lat;
  double? _lng;
  VistaDireccion _vista = VistaDireccion.formulario;
  bool _pideColonia = false;
  bool _fueraDeLista = false;

  bool get esEdicion => editar != null;
  List<ZonaColonia> get colonias => _colonias;
  String? get colonia => _colonia;
  bool get cargandoColonias => _cargandoColonias;
  bool get guardando => _guardando;
  bool get ubicando => _ubicando;

  /// Cómo terminó el último «Usar mi ubicación actual» (null si no se ha
  /// usado).
  EstadoUbicacion? get estadoUbicacion => _estadoUbicacion;

  /// Cómo terminó la lectura de la dirección (null si no se llegó a pedir).
  EstadoGeocodificacion? get estadoDireccion => _estadoDireccion;

  VistaDireccion get vista => _vista;
  bool get muestraTarjeta => _vista == VistaDireccion.tarjeta;

  /// ¿Ya se agregaron las coordenadas del teléfono?
  bool get conUbicacion => _lat != null && _lng != null;

  /// En la tarjeta: la colonia que leyó el teléfono no está en la lista de
  /// envío (o no vino) y el cliente tiene que elegirla.
  bool get pideColonia => _pideColonia;

  /// El cliente dijo que su colonia no está en la lista: no hay envío.
  bool get sinEnvio => _fueraDeLista;

  /// La colonia como la leyó el teléfono (para mostrarla si no coincide).
  String? get coloniaLeida => _detectada?.colonia;

  /// «Calle y número» como lo leyó el teléfono, sin número si no vino.
  String? get calleDetectada {
    final calle = _detectada?.calle;
    if (calle == null) return null;
    final numero = _detectada?.numero;
    return numero == null ? calle : '$calle $numero';
  }

  /// El texto bajo el botón, según cómo terminó.
  String? get avisoUbicacion => switch (_estadoUbicacion) {
        null => null,
        EstadoUbicacion.lista => _detectada?.calle != null
            ? 'Ubicación agregada: el repartidor llegará a este punto.'
            : 'Agregamos tu ubicación, pero no pudimos leer la dirección. '
                'Escríbela y la guardamos con el punto exacto.',
        EstadoUbicacion.servicioApagado =>
          'Activa la ubicación del teléfono e intenta de nuevo.',
        EstadoUbicacion.sinPermiso =>
          'Sin permiso de ubicación: puedes guardar la dirección así.',
        EstadoUbicacion.sinPermisoParaSiempre =>
          'El permiso de ubicación está apagado. Puedes darlo en Ajustes.',
        EstadoUbicacion.aproximada =>
          'Tu teléfono compartió solo la ubicación aproximada y no sirve '
          'para llegar. Escribe la dirección o da la ubicación precisa en '
          'Ajustes.',
        EstadoUbicacion.fallo =>
          'No pudimos leer tu ubicación. Puedes guardar la dirección así.',
      };

  /// ¿El desenlace se arregla desde los Ajustes de la app?
  bool get ofreceAjustes =>
      _estadoUbicacion == EstadoUbicacion.sinPermisoParaSiempre ||
      _estadoUbicacion == EstadoUbicacion.aproximada;

  /// ¿La ubicación del teléfono quedó apagada? (rechazó el diálogo de Google
  /// o el teléfono no lo tiene).
  bool get ofreceActivarUbicacion =>
      _estadoUbicacion == EstadoUbicacion.servicioApagado;

  /// Lo que va en un campo al llenarlo con la ubicación: lo que el cliente
  /// ya escribió se queda; solo un campo vacío toma [sugerido].
  static String rellenar(String actual, String? sugerido) =>
      actual.trim().isEmpty && sugerido != null ? sugerido : actual;

  /// ¿Trae número? El backend exige al menos un dígito en la calle.
  static bool tieneNumero(String calle) => RegExp(r'\d').hasMatch(calle);

  /// Pide el permiso (si hace falta), agrega las coordenadas del teléfono y
  /// busca su dirección. La vista ya explicó para qué se piden.
  Future<void> usarMiUbicacion() async {
    if (_ubicando) return;
    _ubicando = true;
    notifyListeners();
    final resultado = await _ubicador.ubicacionActual();
    if (_cerrado) return;
    _estadoUbicacion = resultado.estado;
    if (resultado.estado == EstadoUbicacion.fallo) {
      _monitor.fallo('ubicacion', resultado.tipoError ?? 'otro');
    }
    final lat = resultado.lat;
    final lng = resultado.lng;
    if (resultado.estado == EstadoUbicacion.lista &&
        lat != null &&
        lng != null) {
      _lat = lat;
      _lng = lng;
      await _leerDireccion(lat, lng);
      if (_cerrado) return;
    }
    _ubicando = false;
    notifyListeners();
  }

  Future<void> _leerDireccion(double lat, double lng) async {
    final leida = await _geocodificador.direccionEn(lat, lng);
    if (_cerrado) return;
    _estadoDireccion = leida.estado;
    if (leida.estado == EstadoGeocodificacion.fallo) {
      _monitor.fallo('direccion', leida.tipoError ?? 'otro');
    }
    _detectada = leida.direccion;
    // Para reconocer la colonia hace falta la lista.
    await (_cargaColonias ?? cargarColonias());
    if (_cerrado) return;
    final enLista = coloniaDeLaLista(_detectada?.colonia);
    // Nunca se cambia una colonia que el cliente ya eligió.
    _colonia ??= enLista?.colonia;
    if (_detectada?.calle != null) {
      _vista = VistaDireccion.tarjeta;
      _pideColonia = _colonia == null;
      _fueraDeLista = false;
    }
    // Solo en depuración y sin valores: cómo terminó la lectura.
    PierLog.debug('Ubicación: dirección ${leida.estado.name}'
        '${leida.tipoError == null ? '' : ' (${leida.tipoError})'}, '
        'colonia en la lista: ${enLista != null}, tarjeta: $muestraTarjeta');
  }

  /// La colonia de la lista que corresponde a [nombre], comparadas como en
  /// el backend ([normalizarColonia]).
  ZonaColonia? coloniaDeLaLista(String? nombre) {
    if (nombre == null) return null;
    final buscada = normalizarColonia(nombre);
    return _colonias
        .where((c) => normalizarColonia(c.colonia) == buscada)
        .firstOrNull;
  }

  /// «Corregir»: de la tarjeta al formulario, ya lleno (los textos los
  /// conserva la vista).
  void corregir() {
    _vista = VistaDireccion.formulario;
    _fueraDeLista = false;
    notifyListeners();
  }

  /// Abre los ajustes de la app para dar el permiso (o la precisión).
  Future<bool> abrirAjustes() => _ubicador.abrirAjustes();

  /// Abre los ajustes del teléfono para encender la ubicación.
  Future<bool> abrirAjustesDeUbicacion() => _ubicador.abrirAjustesDeUbicacion();

  /// Tarifa de envío de la colonia elegida.
  double? get tarifa =>
      _colonias.where((c) => c.colonia == _colonia).firstOrNull?.tarifa;

  /// En edición preselecciona la colonia actual si sigue con cobertura.
  Future<void> cargarColonias() => _cargaColonias = _cargarColonias();

  Future<void> _cargarColonias() async {
    try {
      _colonias = await _repo.listarColonias();
      final actual = editar?.colonia;
      if (actual != null && _colonias.any((c) => c.colonia == actual)) {
        _colonia = actual;
      }
    } on ApiException {
      // Sin colonias: la vista avisa que no hay cobertura.
    }
    if (_cerrado) return;
    _cargandoColonias = false;
    notifyListeners();
  }

  /// [coloniaFueraDeLista] quiere decir que su colonia no tiene envío.
  void elegirColonia(String? colonia) {
    _fueraDeLista = colonia == coloniaFueraDeLista;
    _colonia = _fueraDeLista ? null : colonia;
    notifyListeners();
  }

  /// Guarda la dirección. En edición la colonia puede quedar sin tocar (el
  /// backend conserva la actual); al crear es obligatoria. Con [exigeNumero]
  /// (la tarjeta) la calle debe traer número. Devuelve la dirección guardada
  /// o el mensaje de error.
  Future<(DireccionCliente?, String?)> guardar({
    required String alias,
    required String calle,
    required String referencias,
    required String telefono,
    bool exigeNumero = false,
  }) async {
    if (alias.trim().isEmpty ||
        calle.trim().isEmpty ||
        (_colonia == null && !esEdicion)) {
      return (null, 'Completa alias, calle y número, y colonia');
    }
    if (exigeNumero && !tieneNumero(calle)) return (null, faltaNumero);
    _guardando = true;
    notifyListeners();
    try {
      final guardada = await _repo.guardarDireccion({
        'alias': alias.trim(),
        'calle_numero': calle.trim(),
        if (_colonia != null) 'colonia': _colonia,
        'referencias': referencias.trim(),
        'telefono_contacto': telefono.trim(),
        if (conUbicacion) ...{'lat': _lat, 'lng': _lng},
      }, id: editar?.id);
      return (guardada, null);
    } on ApiException catch (e) {
      return (null, e.message);
    } finally {
      if (!_cerrado) {
        _guardando = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
