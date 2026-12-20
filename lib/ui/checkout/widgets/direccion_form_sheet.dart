// lib/ui/checkout/widgets/direccion_form_sheet.dart
//
// Hoja para agregar o editar una dirección de entrega. Arriba, «Usar mi
// ubicación actual» (#227): con la posición, el teléfono lee la dirección y
// la hoja la propone en la tarjeta «¿Entregamos aquí?» (si todo salió, es un
// solo toque); escribirla a mano queda abajo, como segunda opción. La
// colonia se elige de la lista con cobertura (GET /zonas-envio/colonias)
// para garantizar tarifa. Con [editar] precarga los campos y actualiza.
// Devuelve la DireccionCliente guardada por Navigator.pop.
//
// Movimiento: la hoja sube con la curva enfática de Pier y sus campos llegan
// en cascada; el indicador de la colonia se funde con la lista sin saltos,
// la fila del envío abre su espacio al elegir colonia y, si no se pudo
// guardar, los campos se sacuden junto con el aviso.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/direccion_model.dart';
import 'package:pier_reposteria/ui/checkout/view_model/direccion_form_view_model.dart';
import 'package:pier_reposteria/ui/checkout/widgets/tamano_animado.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/explicacion_permiso.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:provider/provider.dart';

/// Abre la hoja y devuelve la dirección guardada (null si se cerró). Si la
/// colonia del cliente no tiene envío y elige recoger, la hoja se cierra y
/// llama a [alPreferirRecoger].
Future<DireccionCliente?> mostrarFormularioDireccion(
  BuildContext context, {
  DireccionCliente? editar,
  VoidCallback? alPreferirRecoger,
}) {
  return showModalBottomSheet<DireccionCliente>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    sheetAnimationStyle: AppMovimiento.estiloHoja(context),
    builder: (_) => DireccionFormSheet(
      editar: editar,
      alPreferirRecoger: alPreferirRecoger,
    ),
  );
}

class DireccionFormSheet extends StatefulWidget {
  const DireccionFormSheet({
    this.editar,
    this.viewModel,
    this.alPreferirRecoger,
    super.key,
  });

  final DireccionCliente? editar;

  /// Para pruebas; si es null la hoja crea el suyo.
  final DireccionFormViewModel? viewModel;

  /// «Recoger en sucursal» cuando la colonia no tiene envío.
  final VoidCallback? alPreferirRecoger;

  @override
  State<DireccionFormSheet> createState() => _DireccionFormSheetState();
}

class _DireccionFormSheetState extends State<DireccionFormSheet> {
  late final DireccionFormViewModel _vm = widget.viewModel ??
      DireccionFormViewModel(
        repo: context.read(),
        configuracion: context.read(),
        editar: widget.editar,
      );
  final _aliasCtrl = TextEditingController();
  final _calleCtrl = TextEditingController();
  final _numeroCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _telCtrl = TextEditingController();

  /// Los alias de un toque en la tarjeta; cualquier otro es «Otro».
  static const _aliasesFijos = ['Casa', 'Trabajo'];

  // La tarjeta pide el número si la calle no lo trae.
  bool _pideNumero = false;

  // El alias se escribe a mano («Otro»).
  bool _aliasOtro = false;

  // Cada intento de guardar que falla sacude los campos una vez.
  int _errores = 0;

  // La fila del envío conserva su monto mientras se cierra.
  double _ultimaTarifa = 0;

  @override
  void initState() {
    super.initState();
    final e = _vm.editar;
    if (e != null) {
      _aliasCtrl.text = e.alias;
      _calleCtrl.text = e.calleNumero;
      _refCtrl.text = e.referencias ?? '';
      _telCtrl.text = e.telefonoContacto ?? '';
    }
    unawaited(_vm.cargarColonias());
  }

  @override
  void dispose() {
    _aliasCtrl.dispose();
    _calleCtrl.dispose();
    _numeroCtrl.dispose();
    _refCtrl.dispose();
    _telCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final enTarjeta = _vm.muestraTarjeta;
    final calle = enTarjeta && _pideNumero
        ? '${_calleCtrl.text.trim()} ${_numeroCtrl.text.trim()}'.trim()
        : _calleCtrl.text;
    final (guardada, error) = await _vm.guardar(
      alias: _aliasCtrl.text,
      calle: calle,
      referencias: _refCtrl.text,
      telefono: _telCtrl.text,
      exigeNumero: enTarjeta,
    );
    if (!mounted) return;
    if (guardada != null) {
      Navigator.pop(context, guardada);
      return;
    }
    setState(() => _errores++);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error ?? 'No se pudo guardar la dirección', style: TextStyle(color: AppColors.textoSobreError)),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// «Usar mi ubicación actual» (#227): primero explica para qué; solo si el
  /// cliente sigue se pide el permiso. Con la dirección leída, la tarjeta
  /// toma solo los campos vacíos: lo que el cliente ya escribió se queda.
  Future<void> _usarUbicacion() async {
    if (!await explicarPermiso(context, ExplicacionDePermiso.ubicacion)) return;
    await _vm.usarMiUbicacion();
    if (!mounted || !_vm.muestraTarjeta) return;
    setState(() {
      _calleCtrl.text =
          DireccionFormViewModel.rellenar(_calleCtrl.text, _vm.calleDetectada);
      _aliasCtrl.text =
          DireccionFormViewModel.rellenar(_aliasCtrl.text, _aliasesFijos.first);
      _aliasOtro = !_aliasesFijos.contains(_aliasCtrl.text.trim());
      _pideNumero = !DireccionFormViewModel.tieneNumero(_calleCtrl.text);
    });
  }

  /// «Corregir»: el formulario, ya lleno. El número que se escribió en la
  /// tarjeta pasa a «Calle y número».
  void _corregir() {
    final numero = _numeroCtrl.text.trim();
    if (_pideNumero && numero.isNotEmpty) {
      _calleCtrl.text = '${_calleCtrl.text.trim()} $numero';
      _numeroCtrl.clear();
    }
    _pideNumero = false;
    _vm.corregir();
  }

  /// La colonia no tiene envío: se cierra la hoja y el pago pasa a recoger.
  Future<void> _recogerEnSucursal() async {
    await Navigator.maybePop(context);
    widget.alPreferirRecoger?.call();
  }

  void _elegirAlias(String alias) => setState(() {
        _aliasOtro = false;
        _aliasCtrl.text = alias;
      });

  /// «Otro»: si el alias era uno de los fijos se vacía para escribirlo; si
  /// el cliente ya había escrito uno, se queda.
  void _aliasPropio() => setState(() {
        if (_aliasesFijos.contains(_aliasCtrl.text.trim())) _aliasCtrl.clear();
        _aliasOtro = true;
      });

  /// Un renglón de la cascada: llega cuando la hoja ya casi terminó de
  /// subir, cada uno un paso después del anterior.
  Widget _paso(int orden, Widget hijo) => EntradaSuave(
        orden: orden,
        retraso: AppMovimiento.trasEmpuje,
        desplazamiento: const Offset(0, AppMovimiento.distanciaCorta),
        child: hijo,
      );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final vm = _vm;
        final tarifa = vm.tarifa;
        if (tarifa != null) _ultimaTarifa = tarifa;
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44, height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.textSecondary.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                _paso(
                  0,
                  Text(vm.esEdicion ? 'Editar dirección' : 'Nueva dirección',
                      style: const TextStyle(
                          fontFamily: 'Playfair Display',
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary)),
                ),
                const SizedBox(height: 18),
                // La tarjeta «¿Entregamos aquí?» se funde con el formulario.
                TamanoAnimado(
                  child: CambioAnimado(
                    tipo: TipoCambio.atravesar,
                    alineacion: AlignmentDirectional.topStart,
                    child: vm.muestraTarjeta
                        ? KeyedSubtree(
                            key: const ValueKey('tarjeta'), child: _tarjeta(vm))
                        : KeyedSubtree(
                            key: const ValueKey('formulario'),
                            child: _formulario(vm, tarifa)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// El formulario a mano, con «Usar mi ubicación actual» arriba.
  Widget _formulario(DireccionFormViewModel vm, double? tarifa) {
    final envio = 'Envío: \$${_ultimaTarifa.toStringAsFixed(0)} MXN';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _paso(1, _Ubicacion(vm: vm, alUsar: _usarUbicacion)),
        if (!vm.conUbicacion) ...[
          const SizedBox(height: 14),
          _paso(1, const _Separador('O escríbela a mano')),
        ],
        const SizedBox(height: 14),
        // Los datos obligatorios: se sacuden si no se pudo guardar.
        Sacudida(
          disparo: _errores,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _paso(2, _Campo(_aliasCtrl, 'Alias (Casa, Trabajo…)', LucideIcons.bookmark)),
              const SizedBox(height: 12),
              _paso(2, _Campo(_calleCtrl, 'Calle y número, interior', LucideIcons.house)),
              const SizedBox(height: 12),
              // Colonia (solo las que tienen cobertura): el indicador
              // se funde con la lista (o con el aviso) sin saltar.
              _paso(
                3,
                TamanoAnimado(
                  child: CambioAnimado(
                    tipo: TipoCambio.atravesar,
                    alineacion: AlignmentDirectional.topStart,
                    child: _colonia(vm),
                  ),
                ),
              ),
              // El envío abre su espacio al elegir colonia.
              Aparicion(
                visible: tarifa != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(children: [
                    Icon(LucideIcons.truck,
                        size: 16, color: AppColors.pierVerde),
                    const SizedBox(width: 6),
                    CambioAnimado(
                      tipo: TipoCambio.subir,
                      child: Text(envio,
                          key: ValueKey(envio),
                          style: TextStyle(
                              fontSize: 13,
                              color: AppColors.pierVerde,
                              fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _paso(4, _Campo(_refCtrl, 'Referencias (opcional)', LucideIcons.info)),
        const SizedBox(height: 12),
        _paso(
          5,
          _Campo(_telCtrl, 'Teléfono de contacto (opcional)', LucideIcons.phone,
              teclado: TextInputType.phone),
        ),
        const SizedBox(height: 22),
        _paso(6, _botonGuardar(vm)),
      ],
    );
  }

  /// «¿Entregamos aquí?»: lo que leyó el teléfono y solo lo que falta. En
  /// otra ciudad se muestra la colonia leída, no la de la lista.
  Widget _tarjeta(DireccionFormViewModel vm) {
    final colonia = vm.fueraDeCiudad ? vm.coloniaLeida : vm.colonia;
    final ciudad = vm.ciudadLeida;
    final tarifa = vm.tarifa;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Sacudida(
          disparo: _errores,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: AppColors.pierVerde.withValues(alpha: 0.4),
                  width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(LucideIcons.mapPin, size: 20, color: AppColors.pierVerde),
                  const SizedBox(width: 8),
                  // Flexible: con la letra grande (#402) baja de renglón.
                  const Flexible(
                    child: Text('¿Entregamos aquí?',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(_calleCtrl.text,
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                if (_pideNumero) ...[
                  const SizedBox(height: 8),
                  const Text('Falta el número: escríbelo para que el repartidor encuentre la casa.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  _Campo(_numeroCtrl, 'Número (exterior e interior)', LucideIcons.hash),
                ],
                const SizedBox(height: 10),
                if (vm.pideColonia) ...[
                  Text(
                      vm.coloniaLeida == null
                          ? 'Elige tu colonia de la lista de envío.'
                          : ciudad == null
                              ? 'Confirma tu colonia en la lista de envío.'
                              : 'No encontramos «${vm.coloniaLeida}» en la lista de envío. Elige tu colonia.',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  _colonia(vm, conFueraDeLista: true),
                ] else if (colonia != null)
                  _renglonLeido(LucideIcons.building2, colonia),
                if (ciudad != null) ...[
                  const SizedBox(height: 6),
                  _renglonLeido(LucideIcons.landmark, ciudad),
                ],
                if (vm.sinEnvio) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                        vm.fueraDeCiudad
                            ? 'Solo entregamos a domicilio en ${vm.ciudadDeEnvio}. Puedes recoger tu pedido en sucursal.'
                            : 'No tenemos envío a domicilio a tu colonia. Puedes recoger tu pedido en sucursal.',
                        style: const TextStyle(fontSize: 13, color: AppColors.error)),
                  ),
                ] else if (tarifa != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    Icon(LucideIcons.truck, size: 16, color: AppColors.pierVerde),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('Envío: \$${tarifa.toStringAsFixed(0)} MXN',
                          style: TextStyle(
                              fontSize: 13,
                              color: AppColors.pierVerde,
                              fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ],
                if (!vm.sinEnvio) ...[
                  const SizedBox(height: 14),
                  const Text('¿Cómo la llamamos?',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, children: [
                    for (final alias in _aliasesFijos)
                      _chipAlias(alias,
                          elegido: !_aliasOtro && _aliasCtrl.text.trim() == alias,
                          alElegir: () => _elegirAlias(alias)),
                    _chipAlias('Otro', elegido: _aliasOtro, alElegir: _aliasPropio),
                  ]),
                  if (_aliasOtro) ...[
                    const SizedBox(height: 8),
                    _Campo(_aliasCtrl, 'Alias (Casa de mamá, Oficina…)', LucideIcons.bookmark),
                  ],
                  const SizedBox(height: 12),
                  _Campo(_refCtrl, 'Referencias para el repartidor', LucideIcons.info),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (vm.sinEnvio)
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _recogerEnSucursal,
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.pierVerdeRelleno,
                  foregroundColor: Colors.white),
              icon: const Icon(LucideIcons.store, size: 18),
              label: const Text('Recoger en sucursal',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ),
          )
        else
          _botonGuardar(vm),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: _corregir,
            child: const Text('Corregir'),
          ),
        ),
      ],
    );
  }

  /// Un renglón de la tarjeta con lo que leyó el teléfono (colonia, ciudad).
  Widget _renglonLeido(IconData icono, String texto) => Row(children: [
        Icon(icono, size: 16, color: AppColors.pierVerde),
        const SizedBox(width: 6),
        Flexible(
          child: Text(texto,
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
        ),
      ]);

  /// Un alias de un toque. El chipTheme pinta la elegida de verde sólido con
  /// texto verde (no se leería): como en el resto de la app, la elegida
  /// lleva el tinte de 18 % y el texto se oscurece lo justo para 4.5:1 sobre
  /// la tarjeta blanca (#397).
  Widget _chipAlias(String alias,
          {required bool elegido, required VoidCallback alElegir}) =>
      ChoiceChip(
        label: Text(alias),
        selected: elegido,
        onSelected: (_) => alElegir(),
        selectedColor: AppColors.pierVerde.withValues(alpha: 0.18),
        labelStyle: TextStyle(
          color: AppColors.textoVerdeSobre(Color.alphaBlend(
            AppColors.pierVerde.withValues(alpha: elegido ? 0.18 : 0.08),
            Colors.white,
          )),
        ),
      );

  Widget _botonGuardar(DireccionFormViewModel vm) => SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: vm.guardando ? null : _guardar,
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.pierVerdeRelleno),
          // Texto ↔ indicador dentro del mismo botón.
          child: CambioAnimado(
            tipo: TipoCambio.escalar,
            alineacion: Alignment.center,
            child: vm.guardando
                ? const SizedBox(
                    key: ValueKey('guardando'),
                    width: 20, height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Text(vm.esEdicion ? 'Guardar cambios' : 'Guardar dirección',
                    key: const ValueKey('guardar'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold)),
          ),
        ),
      );

  /// La colonia según el estado: cargando, sin cobertura o la lista. En la
  /// tarjeta ([conFueraDeLista]) la lista termina con «Mi colonia no está en
  /// la lista».
  Widget _colonia(DireccionFormViewModel vm, {bool conFueraDeLista = false}) {
    if (vm.cargandoColonias) {
      return KeyedSubtree(
        key: const ValueKey('cargando'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
              child: CircularProgressIndicator(
                  color: AppColors.pierVerde, strokeWidth: 2)),
        ),
      );
    }
    if (vm.colonias.isEmpty) {
      return KeyedSubtree(
        key: const ValueKey('sin-cobertura'),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
              'Aún no hay colonias con cobertura de envío. Recoge en sucursal.',
              style: TextStyle(fontSize: 13, color: AppColors.error)),
        ),
      );
    }
    return KeyedSubtree(
      key: const ValueKey('colonias'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: AppColors.textSecondary.withValues(alpha: 0.2)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            hint: Row(children: [
              Icon(LucideIcons.building2,
                  size: 20, color: AppColors.pierVerde),
              const SizedBox(width: 10),
              const Text('Colonia'),
            ]),
            value: vm.sinEnvio
                ? DireccionFormViewModel.coloniaFueraDeLista
                : vm.colonia,
            icon: Icon(LucideIcons.chevronDown, color: AppColors.pierVerde),
            items: [
              for (final c in vm.colonias)
                DropdownMenuItem(
                  value: c.colonia,
                  child: Text('${c.colonia}  ·  \$${c.tarifaTexto} envío',
                      style: const TextStyle(fontSize: 14)),
                ),
              if (conFueraDeLista)
                const DropdownMenuItem(
                  value: DireccionFormViewModel.coloniaFueraDeLista,
                  child: Text('Mi colonia no está en la lista',
                      style: TextStyle(fontSize: 14)),
                ),
            ],
            onChanged: vm.elegirColonia,
          ),
        ),
      ),
    );
  }
}

/// «O escríbela a mano»: separa la ubicación del formulario.
class _Separador extends StatelessWidget {
  const _Separador(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final linea = Expanded(
      child: Divider(color: AppColors.textSecondary.withValues(alpha: 0.25)),
    );
    return Row(children: [
      linea,
      Flexible(
        flex: 3,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(texto,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
      ),
      linea,
    ]);
  }
}

class _Campo extends StatelessWidget {
  const _Campo(this.controlador, this.pista, this.icono,
      {this.teclado = TextInputType.text});

  final TextEditingController controlador;
  final String pista;
  final IconData icono;
  final TextInputType teclado;

  @override
  Widget build(BuildContext context) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.textSecondary.withValues(alpha: 0.2)),
    );
    return TextField(
      controller: controlador,
      keyboardType: teclado,
      textCapitalization: teclado == TextInputType.phone
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: pista,
        prefixIcon: Icon(icono, color: AppColors.pierVerde, size: 20),
        filled: true,
        fillColor: Colors.white,
        border: borde,
        enabledBorder: borde,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.pierVerde, width: 1.5),
        ),
      ),
    );
  }
}

/// «Usar mi ubicación actual» y cómo terminó (#227). Si el permiso se negó
/// para siempre o el teléfono compartió solo la ubicación aproximada, ofrece
/// abrir los Ajustes de la app; si la ubicación del teléfono quedó apagada,
/// «Activar ubicación».
class _Ubicacion extends StatelessWidget {
  const _Ubicacion({required this.vm, required this.alUsar});

  final DireccionFormViewModel vm;
  final VoidCallback alUsar;

  @override
  Widget build(BuildContext context) {
    final aviso = vm.avisoUbicacion;
    final texto = vm.ubicando
        ? 'Buscando tu dirección…'
        : vm.conUbicacion
            ? 'Ubicación agregada'
            : 'Usar mi ubicación actual';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            onPressed: vm.ubicando ? null : alUsar,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.pierVerde,
              side: BorderSide(
                  color: AppColors.pierVerde.withValues(alpha: 0.6), width: 1.5),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: vm.ubicando
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(vm.conUbicacion ? LucideIcons.circleCheck : LucideIcons.mapPin,
                    size: 20),
            label: Text(texto,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ),
        ),
        if (aviso != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(aviso,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ),
        if (vm.ofreceAjustes)
          TextButton(
            onPressed: vm.abrirAjustes,
            child: const Text('Abrir Ajustes'),
          ),
        if (vm.ofreceActivarUbicacion)
          TextButton(
            onPressed: vm.abrirAjustesDeUbicacion,
            child: const Text('Activar ubicación'),
          ),
      ],
    );
  }
}
