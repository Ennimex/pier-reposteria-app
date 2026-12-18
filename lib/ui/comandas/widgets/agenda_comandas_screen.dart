// lib/ui/comandas/widgets/agenda_comandas_screen.dart
//
// Agenda de comandas (#127), inicio de hornos y decoración en la app: las
// comandas por día con su urgencia y las firmas de cada área, los pendientes
// de mi área, cuatro vistas y búsqueda por folio o cliente. Se actualiza al
// jalar hacia abajo y al volver a la app. Si el backend rechaza la sesión
// (cuenta desactivada o cambiada), la cierra y vuelve al login. La campana
// cuenta las notificaciones sin leer (se consultan cada 2 minutos, #136).
// Empleado, gerencia y dirección capturan comandas nuevas (#130) y desde
// aquí abren los pedidos del día (#137) y la atención a clientes (#138);
// gerencia y dirección, además, la actividad del equipo y la bitácora
// (#139).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/config/business_info.dart';
import 'package:pier_reposteria/domain/models/comanda.dart';
import 'package:pier_reposteria/domain/models/nueva_comanda.dart';
import 'package:pier_reposteria/ui/actividad/widgets/actividad_equipo_screen.dart';
import 'package:pier_reposteria/ui/atencion/widgets/atencion_clientes_screen.dart';
import 'package:pier_reposteria/ui/comandas/view_model/agenda_comandas_view_model.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_partes.dart';
import 'package:pier_reposteria/ui/comandas/widgets/detalle_comanda_screen.dart';
import 'package:pier_reposteria/ui/comandas/widgets/nueva_comanda_screen.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/notification_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/colores_rol.dart';
import 'package:pier_reposteria/ui/core/ui/doble_atras_para_salir.dart';
import 'package:pier_reposteria/ui/core/ui/foco.dart';
import 'package:pier_reposteria/ui/core/ui/franja_rol.dart';
import 'package:pier_reposteria/ui/home/widgets/home_encabezado.dart';
import 'package:pier_reposteria/ui/notifications/widgets/notifications_screen.dart';
import 'package:pier_reposteria/ui/pedidos_personal/widgets/pedidos_del_dia_screen.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Espera tras la última tecla antes de buscar (como la web).
const _esperaBusqueda = Duration(milliseconds: 400);

enum _Opcion { actividad, sitioWeb, cerrarSesion }

class AgendaComandasScreen extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; en la app la pantalla crea el suyo
  /// con el área del rol en sesión.
  const AgendaComandasScreen({super.key, this.viewModel});

  final AgendaComandasViewModel? viewModel;

  @override
  State<AgendaComandasScreen> createState() => _AgendaComandasScreenState();
}

class _AgendaComandasScreenState extends State<AgendaComandasScreen>
    with WidgetsBindingObserver {
  late final AgendaComandasViewModel _vm =
      widget.viewModel ??
      AgendaComandasViewModel(
        repo: context.read(),
        area: AreaProduccion.deRol(context.read<AuthProvider>().rol),
      );
  Timer? _espera;

  // «Presiona atrás otra vez para salir» en «Próximos 15 días» (#412).
  final DobleAtrasParaSalir _salida = DobleAtrasParaSalir();
  bool _verTodas = false;
  bool _saliendo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm.addListener(_revisarSesion);
    unawaited(_vm.cargar());
    context.read<NotificationProvider>().startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_vm.recargar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _espera?.cancel();
    _salida.dispose();
    _vm
      ..removeListener(_revisarSesion)
      ..dispose();
    super.dispose();
  }

  void _buscar(String texto) {
    _espera?.cancel();
    _espera = Timer(_esperaBusqueda, () => unawaited(_vm.buscar(texto)));
  }

  void _revisarSesion() {
    if (!_vm.sesionInvalida || _saliendo) return;
    _saliendo = true;
    unawaited(salirDeComandas(context, mensaje: _vm.error));
  }

  /// Abre [pantalla] encima de la agenda. Antes le quita el foco al
  /// buscador: al volver, el teclado no se abre solo (#280).
  Future<T?> _ir<T>(Widget pantalla) {
    soltarFoco();
    return Navigator.push<T>(
      context,
      MaterialPageRoute<T>(builder: (_) => pantalla),
    );
  }

  /// Abre el detalle; al volver, la agenda se actualiza (pudo confirmar).
  Future<void> _abrir(ResumenComanda comanda) => _abrirDetalle(comanda.id);

  Future<void> _abrirDetalle(int id) async {
    await _ir<void>(DetalleComandaScreen(id: id));
    if (mounted) unawaited(_vm.recargar());
  }

  /// Abre las notificaciones; al volver, la agenda se actualiza (pudo
  /// abrir y confirmar una comanda desde ahí).
  Future<void> _abrirNotificaciones() async {
    await _ir<void>(const NotificationsScreen());
    if (mounted) unawaited(_vm.recargar());
  }

  /// Captura una comanda; al volver, la agenda se actualiza.
  /// Captura una comanda; si se creó, abre su detalle (la agenda se
  /// actualiza al volver de él).
  Future<void> _nueva() async {
    final creada = await _ir<ComandaCreada>(const NuevaComandaScreen());
    if (!mounted) return;
    if (creada == null) {
      unawaited(_vm.recargar());
      return;
    }
    await _abrirDetalle(creada.id);
  }

  Future<void> _abrirPedidos() => _ir<void>(const PedidosDelDiaScreen());

  Future<void> _abrirAtencion() => _ir<void>(const AtencionClientesScreen());

  Future<void> _abrirActividad() => _ir<void>(const ActividadEquipoScreen());

  Future<void> _abrirSitio() async {
    final ok = await launchUrl(
      Uri.parse(BusinessInfo.sitioWeb),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) avisoComandas(context, 'No se pudo abrir el sitio web');
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _alAtras();
      },
      child: _pantalla(context),
    );
  }

  /// Atrás en la raíz del personal (#412): en otra vista regresa a
  /// «Próximos 15 días»; ahí, el primero avisa y el segundo, en menos de
  /// 2 s, sale.
  Future<void> _alAtras() async {
    if (_vm.vista != VistaAgenda.proximas) {
      unawaited(_vm.cambiarVista(VistaAgenda.proximas));
      _salida.olvidar();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    await _salida.atras(context);
  }

  Widget _pantalla(BuildContext context) {
    final area = _vm.area;
    // Gerencia y dirección también supervisan al equipo (#139).
    final auth = context.read<AuthProvider>();
    final supervisa = auth.isGerencia || auth.isDireccion;
    // El rol, bajo la barra: no depende solo del color (#397).
    final rol = nombreDeRol(auth.rol);
    return Scaffold(
      backgroundColor: AppColors.pierArena,
      // Producción (hornos y decoración) solo confirma: no captura.
      floatingActionButton: area == null
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.pierVerdeRelleno,
              foregroundColor: Colors.white,
              onPressed: () => unawaited(_nueva()),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Nueva comanda'),
            )
          : null,
      appBar: AppBar(
        backgroundColor: AppColors.pierVerdeRelleno,
        foregroundColor: Colors.white,
        title: const Text('Comandas'),
        bottom: rol == null
            ? null
            : FranjaRol(nombre: rol, escala: MediaQuery.textScalerOf(context)),
        actions: [
          if (area == null) ...[
            IconButton(
              tooltip: 'Pedidos del día',
              icon: const Icon(LucideIcons.shoppingBag),
              onPressed: () => unawaited(_abrirPedidos()),
            ),
            IconButton(
              tooltip: 'Atención a clientes',
              icon: const Icon(LucideIcons.messagesSquare),
              onPressed: () => unawaited(_abrirAtencion()),
            ),
          ],
          Tooltip(
            message: 'Notificaciones',
            child: GestureDetector(
              onTap: () => unawaited(_abrirNotificaciones()),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Builder(
                  builder: (context) => CampanaNotificaciones(
                    cantidad: context.watch<NotificationProvider>().noLeidas,
                  ),
                ),
              ),
            ),
          ),
          PopupMenuButton<_Opcion>(
            tooltip: 'Más opciones',
            icon: const Icon(LucideIcons.ellipsisVertical),
            // El menú también es una ruta: al cerrarlo, el buscador no
            // recupera el foco (#280).
            onOpened: soltarFoco,
            onSelected: (o) => unawaited(switch (o) {
              _Opcion.actividad => _abrirActividad(),
              _Opcion.sitioWeb => _abrirSitio(),
              _Opcion.cerrarSesion => salirDeComandas(context),
            }),
            itemBuilder: (_) => [
              // En el menú y no en la barra: con su botón, el título de
              // gerencia y dirección se cortaba a 360 dp (#397).
              if (supervisa)
                const PopupMenuItem(
                  value: _Opcion.actividad,
                  child: Text('Actividad del equipo'),
                ),
              const PopupMenuItem(
                value: _Opcion.sitioWeb,
                child: Text('Abrir panel web'),
              ),
              const PopupMenuItem(
                value: _Opcion.cerrarSesion,
                child: Text('Cerrar sesión'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              onChanged: _buscar,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Buscar por folio o cliente',
                prefixIcon: const Icon(LucideIcons.search, size: 20),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _vm,
              builder: (context, _) => Column(
                children: [
                  _SelectorVistas(
                    vista: _vm.vista,
                    alCambiar: _vm.cambiarVista,
                  ),
                  Expanded(child: _contenido()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_vm.cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_vm.tieneDatos && _vm.error != null) {
      return SingleChildScrollView(
        child: EstadoAgenda(
          icono: LucideIcons.circleAlert,
          titulo: 'No pudimos cargar las comandas',
          detalle: _vm.error,
          accion: 'Reintentar',
          alAccion: () => unawaited(_vm.cargar()),
        ),
      );
    }
    final area = _vm.area;
    final pendientes = _vm.pendientes;
    final grupos = _vm.grupos;
    return RefreshIndicator(
      onRefresh: _vm.recargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_vm.error != null) _AvisoError(_vm.error!),
          if (area != null &&
              pendientes != null &&
              !_vm.vista.esHistorica &&
              _vm.busqueda.isEmpty)
            SeccionPendientes(
              area: area,
              pendientes: pendientes,
              verTodas: _verTodas,
              alAlternar: () => setState(() => _verTodas = !_verTodas),
              alAbrir: _abrir,
            ),
          if (grupos.isEmpty)
            EstadoAgenda(
              icono: LucideIcons.inbox,
              titulo: _vm.busqueda.isEmpty
                  ? 'No hay comandas en esta vista'
                  : 'Sin resultados para «${_vm.busqueda}»',
            ),
          for (final grupo in grupos) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 8),
              child: Text(
                grupo.titulo,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  // La terracota del día vencido, oscurecida lo justo
                  // sobre el fondo de la agenda (#400)
                  color: grupo.dias < 0 && !_vm.vista.esHistorica
                      ? AppColors.textoSobre(
                          AppColors.error, AppColors.pierArenaOscuro)
                      : AppColors.textPrimary,
                ),
              ),
            ),
            for (final c in grupo.comandas)
              TarjetaComanda(c, alTocar: () => _abrir(c)),
          ],
        ],
      ),
    );
  }
}

class _SelectorVistas extends StatelessWidget {
  const _SelectorVistas({required this.vista, required this.alCambiar});

  final VistaAgenda vista;
  final ValueChanged<VistaAgenda> alCambiar;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Row(
      children: [
        for (final v in VistaAgenda.values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(v.etiqueta),
              selected: v == vista,
              onSelected: (_) => alCambiar(v),
              selectedColor: AppColors.pierVerde.withValues(alpha: 0.18),
              // Con hornos y decoración, su color no llega a 4.5:1 sobre el
              // tinte del chip (el de chipTheme: 8 %, o 18 % si es la
              // elegida): se oscurece lo justo (#397).
              labelStyle: TextStyle(
                color: AppColors.textoVerdeSobre(Color.alphaBlend(
                  AppColors.pierVerde
                      .withValues(alpha: v == vista ? 0.18 : 0.08),
                  AppColors.pierArena,
                )),
              ),
            ),
          ),
      ],
    ),
  );
}

class _AvisoError extends StatelessWidget {
  const _AvisoError(this.mensaje);

  final String mensaje;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      'No se pudo actualizar: $mensaje',
      style: TextStyle(
        color: AppColors.textoSobre(
          AppColors.error,
          Color.alphaBlend(
            AppColors.error.withValues(alpha: 0.1),
            AppColors.pierArenaOscuro,
          ),
        ),
      ),
    ),
  );
}
