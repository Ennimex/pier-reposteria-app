// lib/ui/home/widgets/home_screen.dart
//
// Inicio (MVVM, Fase 4): la vista arma las secciones con lo que expone
// HomeViewModel (categorías, promociones, reseñas, sucursales, slides y,
// con sesión, pide de nuevo y el pedido activo) y los productos de
// ProductProvider. Las publicaciones van primero (#175): justo después del
// carrusel y las categorías, con sesión de cliente, las 3 más recientes de
// «Novedades de Pier» (#132: FeedViewModel) con «Ver todo»; sin sesión, la
// invitación a entrar. Aquí solo queda escuchar la sesión, el refresco y el
// movimiento de las secciones: cada una
// entra una sola vez, en cascada (la que está más abajo espera a que el scroll
// la traiga), y las que llegan tarde (datos del backend, el pedido activo)
// abren su espacio sin saltos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository.dart';
import 'package:pier_reposteria/domain/models/config_testimonios.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/notification_provider.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/feed/view_model/feed_view_model.dart';
import 'package:pier_reposteria/ui/feed/widgets/novedades_inicio.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:pier_reposteria/ui/home/widgets/home_carrusel.dart';
import 'package:pier_reposteria/ui/home/widgets/home_encabezado.dart';
import 'package:pier_reposteria/ui/home/widgets/home_promociones.dart';
import 'package:pier_reposteria/ui/home/widgets/home_secciones.dart';
import 'package:pier_reposteria/ui/home/widgets/home_sucursal.dart';
import 'package:pier_reposteria/ui/home/widgets/movimiento_inicio.dart';
import 'package:pier_reposteria/utils/logger.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.viewModel, this.feedViewModel});

  /// Para pruebas; si son null la pantalla crea los suyos.
  final HomeViewModel? viewModel;
  final FeedViewModel? feedViewModel;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // El State es dueño del ViewModel (lo crea, lo carga y lo libera).
  late final HomeViewModel _vm = widget.viewModel ??
      HomeViewModel(
        productosRepo: context.read(),
        resenasRepo: context.read(),
        configRepo: context.read(),
        pedidosRepo: context.read(),
      );
  late final FeedViewModel _feed;
  late final AppLifecycleListener _cicloDeVida;
  String? _lastUserEmail;

  // La temporada con la que se pidió la frase bajo el saludo.
  String? _temporadaDeLaFrase;

  // Las secciones que están abriendo su espacio (ver _AperturasEnCurso).
  final _AperturasEnCurso _aperturas = _AperturasEnCurso();

  @override
  void initState() {
    super.initState();
    _feed = widget.feedViewModel ??
        FeedViewModel(
          repo: context.read(),
          configRepo: context.read<ConfiguracionRepository>(),
        );
    PierLog.nav('→ HomeScreen');
    // El Inicio no se vuelve a crear mientras la app vive: al regresar de
    // segundo plano puede tocar otra frase (otra parte del día u otra fecha).
    _cicloDeVida = AppLifecycleListener(onResume: _revisarFrase);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // La frase bajo el saludo, con la temporada que ya se conoce; si el
      // servidor la manda después, didChangeDependencies la revisa.
      final temporada = context.read<TemaProvider>().tema.id;
      _temporadaDeLaFrase = temporada;
      unawaited(_vm.elegirFrase(temporada: temporada));
      unawaited(context.read<ProductProvider>().cargarProductos());
      unawaited(_vm.cargar());
    });
  }

  /// Otra frase si ya toca otro grupo (HomeViewModel.revisarFrase).
  void _revisarFrase() {
    if (!mounted) return;
    final temporada = context.read<TemaProvider>().tema.id;
    _temporadaDeLaFrase = temporada;
    unawaited(_vm.revisarFrase(temporada: temporada));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // La temporada llegó tarde o Dirección la cambió con la app abierta.
    final temporada = context.read<TemaProvider>().tema.id;
    if (_temporadaDeLaFrase != null && temporada != _temporadaDeLaFrase) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revisarFrase());
    }
    final auth = context.read<AuthProvider>();
    final userEmail = auth.currentUser?['email']?.toString();
    if (userEmail == _lastUserEmail) return;
    _lastUserEmail = userEmail;
    if (auth.isAuthenticated && userEmail != null) {
      unawaited(_cargarDatosUsuario());
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _vm.limpiarDatosUsuario();
      });
    }
    // Las publicaciones son solo para el cliente con sesión
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (auth.esCliente) {
        unawaited(_feed.cargar());
      } else {
        _feed.limpiar();
      }
    });
  }

  @override
  void dispose() {
    _cicloDeVida.dispose();
    _vm.dispose();
    _feed.dispose();
    super.dispose();
  }

  Future<void> _cargarDatosUsuario() async {
    if (!context.read<AuthProvider>().isAuthenticated) return;
    context.read<NotificationProvider>().startPolling();
    await _vm.cargarDatosUsuario();
  }

  Future<void> _refrescar() async {
    PierLog.info('Refresh HomeScreen');
    _revisarFrase();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (context.read<AuthProvider>().esCliente) unawaited(_feed.recargar());
    await context.read<ProductProvider>().refrescar();
    unawaited(_vm.cargar());
    await _cargarDatosUsuario();
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    final auth = context.watch<AuthProvider>();
    final productos = context.watch<ProductProvider>();

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final promos = _vm.promociones;
        final pedido = _vm.pedidoActivo;
        return Scaffold(
          backgroundColor: AppColors.pierArena,
          body: RefreshIndicator(
            onRefresh: _refrescar,
            color: AppColors.pierVerde,
            // Lo que ya está al llegar (con context.go) espera a que la
            // página empiece a verse.
            child: VistaInicio(
              retrasoLlegada: AppMovimiento.trasRaiz,
              child: CustomScrollView(
                slivers: [
                  _sliver('encabezado', EntradaInicio(
                    id: 'encabezado',
                    child: HomeEncabezado(
                      auth: auth,
                      frase: _vm.frase,
                      onVolverDeNotificaciones: () =>
                          unawaited(_cargarDatosUsuario()),
                    ),
                  )),
                  // El aviso del pedido abre su espacio al llegar (sin
                  // empujar de golpe lo de abajo) y lo cierra al terminar.
                  _sliver('pedido', RanuraInicio(
                    child: pedido == null
                        ? null
                        : PedidoActivoBanner(
                            pedido: pedido,
                            alCambiar: (_) =>
                                unawaited(_vm.actualizarPedidoActivo()),
                          ),
                  )),
                  _sliver('buscador', const EntradaInicio(
                    id: 'buscador',
                    child: HomeBuscador(),
                  )),
                  _sliver('carrusel', EntradaInicio(
                    id: 'carrusel',
                    child: HomeCarrusel(slides: _vm.slides),
                  )),
                  _sliver('categorias', EntradaInicio(
                    id: 'categorias',
                    child: HomeCategorias(nombres: _vm.nombresCategorias),
                  )),
                  // Las publicaciones van primero (#175): las 3 más recientes
                  // para el cliente; sin sesión, la invitación a entrar. La
                  // primera va con el título; las demás se arman cuando el
                  // scroll las acerca (#341).
                  if (auth.esCliente) ...[
                    _sliver('novedades', EntradaInicio(
                      id: 'novedades',
                      child: NovedadesInicio(feed: _feed),
                    )),
                    MasNovedadesInicio(feed: _feed),
                  ] else if (!auth.isAuthenticated)
                    _sliver('invitacion', const EntradaInicio(
                      id: 'invitacion',
                      child: InvitacionNovedades(),
                    )),
                  _seccion('promo-banner', promos.banner == null
                      ? null
                      : HomePromoBanner(promociones: promos)),
                  _seccion('relampago', promos.relampago.isEmpty
                      ? null
                      : HomeOfertasRelampago(promociones: promos)),
                  _seccion('temporada', promos.temporada.isEmpty
                      ? null
                      : HomeOfertasTemporada(promociones: promos)),
                  _seccion('destacado', promos.destacado.isEmpty
                      ? null
                      : HomePromoDestacado(promociones: promos)),
                  // Destacados arriba de "Pide de nuevo" para mayor visibilidad
                  _seccion('destacados',
                      productos.isLoading || productos.populares.isNotEmpty
                          ? _destacados(productos)
                          : null),
                  _seccion('pide-de-nuevo', auth.isAuthenticated && _vm.hayCompras
                      ? HomeSeccionProductos(
                          title: 'Pide de nuevo',
                          titleIcon: LucideIcons.rotateCcw,
                          productos: _vm.pideDeNuevo(productos.productos),
                        )
                      : null),
                  _seccion('mejor-calificados', productos.mejorCalificados.isEmpty
                      ? null
                      : HomeSeccionProductos(
                          title: 'Mejor calificados',
                          titleIcon: Icons.star_rounded,
                          productos: productos.mejorCalificados,
                        )),
                  _seccion('recien-llegados', productos.nuevos.isEmpty
                      ? null
                      : HomeSeccionProductos(
                          title: 'Recién llegados',
                          titleIcon: LucideIcons.badgeCheck,
                          productos: productos.nuevos,
                        )),
                  _seccion('resenas', _vm.resenasDestacadas.isEmpty
                      ? null
                      : HomeResenasDestacadas(
                          resenas: _vm.resenasDestacadas,
                          titulo: _vm.testimonios?.titulo ??
                              ConfigTestimonios.tituloPorDefecto,
                          subtitulo: _vm.testimonios?.subtitulo,
                        )),
                  _sliver('sucursal', EntradaInicio(
                    id: 'sucursal',
                    child: HomeSucursal(
                      contacto: _vm.contacto,
                      sucursales: _vm.sucursales,
                    ),
                  )),
                  _sliver('por-que', const EntradaInicio(
                    id: 'por-que',
                    child: HomePorQueElegirnos(),
                  )),
                  _sliver('pie', const SizedBox(height: 32)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Destacados: mientras cargan los productos (al abrir o al recargar), un
  /// esqueleto con su misma forma; al llegar, la sección se arma encima, sin
  /// salto de altura.
  Widget _destacados(ProductProvider productos) {
    return AnimatedSize(
      duration: AppMovimiento.reducido(context)
          ? const Duration(milliseconds: 1)
          : AppMovimiento.media,
      curve: AppMovimiento.curvaEstandar,
      alignment: AlignmentDirectional.topStart,
      clipBehavior: Clip.none,
      child: CambioAnimado(
        tipo: TipoCambio.atravesar,
        duracion: AppMovimiento.media,
        child: productos.isLoading
            ? const KeyedSubtree(
                key: ValueKey('esqueleto'),
                child: HomeSeccionProductosEsqueleto(),
              )
            : KeyedSubtree(
                key: const ValueKey('contenido'),
                child: HomeSeccionProductos(
                  title: 'Destacados',
                  titleIcon: Icons.star_rounded,
                  productos: productos.populares,
                ),
              ),
      ),
    );
  }

  // Cada sección tiene su sliver con llave: las que aparecen o se van no
  // le cambian su estado a las demás (el carrusel no vuelve al primer slide
  // ni una lista pierde su scroll).
  Widget _sliver(String id, Widget child) =>
      SliverToBoxAdapter(key: ValueKey('inicio-$id'), child: child);

  /// Sección que puede no estar: su ranura fija abre y cierra el espacio, y
  /// la sección entra al llegar (una sola vez: recargar no la repite). Si
  /// llega cuando su lugar queda lejos de la pantalla, no se arma hasta que
  /// el scroll la acerca.
  Widget _seccion(String id, Widget? seccion) => _SeccionOpcional(
        key: ValueKey('inicio-$id'),
        id: id,
        seccion: seccion,
        aperturas: _aperturas,
      );
}

/// Lleva la cuenta de las secciones del Inicio que están abriendo su espacio.
///
/// Una sección que llega abre su espacio poco a poco (RanuraInicio). En ese
/// cuadro todavía no mide nada, así que las que siguen se ven tan cerca como
/// ella aunque vayan a quedar lejos cuando termine de abrirse, y se armaban
/// todas en cadena (#341). Mientras una abre, a las que siguen se les
/// descuenta el alto que ella va a ocupar.
class _AperturasEnCurso {
  /// Lo que tarda una ranura en abrir su espacio, con un margen.
  static final Duration duracion =
      AppMovimiento.media + const Duration(milliseconds: 50);

  // Marca de tiempo del cuadro en que terminan de abrirse y el alto que
  // todavía no ocupan (estimado: el que se le aparta a una sección).
  Duration? _hasta;
  double _porAbrir = 0;

  /// El alto que todavía no ocupan las secciones que se están abriendo en
  /// el cuadro de [ahora].
  double porAbrir(Duration ahora) {
    final hasta = _hasta;
    if (hasta != null && ahora >= hasta) {
      _hasta = null;
      _porAbrir = 0;
    }
    return _porAbrir;
  }

  /// Una sección empieza a abrir su espacio.
  void empieza(Duration ahora) {
    _porAbrir = porAbrir(ahora) + _SeccionOpcional.altoApartado;
    _hasta = ahora + duracion;
  }

  /// Lo que falta para que terminen de abrirse.
  Duration faltan(Duration ahora) => (_hasta ?? ahora) - ahora;
}

/// El sliver de una sección del Inicio que puede no estar.
///
/// Cuando llegan los datos, las secciones de abajo (ofertas, listas de
/// productos, reseñas) quedan lejos de lo que se ve. Antes se armaban todas
/// en ese mismo cuadro, con sus tarjetas y sus textos, y el Inicio daba un
/// tirón (#341). Ahora la que llega lejos deja apartado su lugar y se arma
/// cuando el scroll la acerca: en cuanto empieza dentro de la pantalla o de
/// la franja que la lista prepara por adelantado. Una vez armada se queda,
/// como las demás.
class _SeccionOpcional extends StatefulWidget {
  const _SeccionOpcional({
    required this.id,
    required this.seccion,
    required this.aperturas,
    super.key,
  });

  final String id;

  /// La sección con sus datos, o null si no hay nada que mostrar.
  final Widget? seccion;

  final _AperturasEnCurso aperturas;

  /// Alto que se le aparta a una sección que todavía no se arma. Si quedara
  /// en cero, las que le siguen estarían igual de cerca y se armarían juntas.
  static const double altoApartado = 300;

  @override
  State<_SeccionOpcional> createState() => _SeccionOpcionalState();
}

class _SeccionOpcionalState extends State<_SeccionOpcional> {
  // Ya estuvo cerca de la pantalla con algo que mostrar.
  bool _armada = false;

  // Tiene qué mostrar, pero llegó lejos: solo aparta su lugar.
  bool _apartada = false;

  // Para volver a medir cuando las de arriba terminen de abrirse.
  Timer? _reintento;

  @override
  void dispose() {
    _reintento?.cancel();
    super.dispose();
  }

  /// Decide si la sección se arma en este cuadro. [alcance] es lo que queda
  /// de la pantalla y de la franja que la lista prepara por adelantado desde
  /// donde empieza la sección: si no queda nada, está lejos.
  void _decidir(double alcance) {
    if (widget.seccion == null) {
      _apartada = false;
      return;
    }
    if (_armada) return;
    if (alcance <= 0) {
      _apartada = true;
      return;
    }
    if (_apartada) {
      // Tenía su lugar apartado y el scroll la acercó: se arma con su alto
      // completo, sin abrirse poco a poco.
      _armada = true;
      _apartada = false;
      return;
    }
    // Acaba de llegar. Si arriba hay otras abriendo su espacio, se mide como
    // si ya lo ocuparan.
    final ahora = WidgetsBinding.instance.currentFrameTimeStamp;
    final aperturas = widget.aperturas;
    if (alcance - aperturas.porAbrir(ahora) > 0) {
      _armada = true;
      aperturas.empieza(ahora);
      return;
    }
    // Solo se ve cerca porque las de arriba todavía no abren: se mide otra
    // vez cuando terminen. Mientras, su ranura sigue cerrada.
    _reintento ??= Timer(
      aperturas.faltan(ahora) + const Duration(milliseconds: 16),
      () {
        _reintento = null;
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, medidas) {
          _decidir(medidas.remainingCacheExtent);
          if (_apartada) {
            return const SliverToBoxAdapter(
              child: SizedBox(height: _SeccionOpcional.altoApartado),
            );
          }
          // Sin armar (no hay nada, o espera a las de arriba) la ranura va
          // cerrada.
          final seccion = _armada ? widget.seccion : null;
          return SliverToBoxAdapter(
            child: RanuraInicio(
              child: seccion == null
                  ? null
                  : EntradaInicio(id: widget.id, child: seccion),
            ),
          );
        },
      );
}
