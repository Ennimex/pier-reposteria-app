// lib/ui/products/widgets/product_detail_screen.dart
//
// Detalle de producto (MVVM, Fase 4): la vista pinta lo que expone
// ProductDetailViewModel (galería, reseñas, favorito, recomendaciones,
// tamaño y cantidad). Aquí solo queda lo que es de la interfaz: navegar,
// mandar a iniciar sesión, los avisos (SnackBar), el rebote de los botones de
// carrito, el vuelo de la miniatura al carrito, la entrada de la hoja de
// información y compartir con el menú del sistema.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/resena_producto.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/auth/widgets/login_screen.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/aviso_pago.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_reporte.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/products/view_model/product_detail_view_model.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_badges.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_compra.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_galeria.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_recomendaciones.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_resenas.dart';
import 'package:pier_reposteria/ui/reviews/widgets/create_review_screen.dart';
import 'package:pier_reposteria/ui/reviews/widgets/product_reviews_screen.dart';
import 'package:pier_reposteria/utils/logger.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    required this.product,
    super.key,
    this.viewModel,
    this.ambitoFoto,
    this.esFavorito = false,
  });

  final Product product;

  /// Para pruebas; si es null la pantalla crea el suyo.
  final ProductDetailViewModel? viewModel;

  /// Ámbito del Hero de la foto (FotoProductoHero.ambito): lo pasa quien
  /// abre el detalle desde una tarjeta con ese mismo ámbito (los
  /// recomendados de otro detalle) para que la foto vuele. Sin ámbito, la
  /// etiqueta es la de siempre (catálogo, favoritos).
  final String? ambitoFoto;

  /// Si quien abre el detalle ya sabe que el producto es favorito (el
  /// catálogo, la lista de favoritos): el corazón sale lleno desde el
  /// principio y, si el servidor no contesta (sin red), se queda así (#275).
  final bool esFavorito;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen>
    with TickerProviderStateMixin {
  // Cada detalle tiene su propio ámbito para las fotos de sus recomendados:
  // un producto recomendado en dos detalles apilados nunca repite etiqueta
  // de Hero.
  static int _detallesAbiertos = 0;

  // El State es dueño del ViewModel (lo crea, lo carga y lo libera).
  late final ProductDetailViewModel _vm = widget.viewModel ??
      ProductDetailViewModel(
        producto: widget.product,
        productosRepo: context.read(),
        favoritosRepo: context.read(),
        resenasRepo: context.read(),
        demandaRepo: context.read(),
        bloqueosRepo: context.read(),
        esFavorito: widget.esFavorito,
      );
  late final AnimationController _cartAnimController;
  late final Animation<double> _cartAnim;
  bool _compartiendo = false;
  bool _agregando = false; // evita doble alta mientras responde el backend

  // Rebote del botón de carrito en las tarjetas de recomendados
  final Map<String, AnimationController> _relatedCartControllers = {};
  final Map<String, Animation<double>> _relatedCartAnims = {};

  // El botón «Añadir»: de ahí sale la miniatura que vuela al carrito.
  final GlobalKey _botonAnadir = GlobalKey();
  final String _ambitoRecomendados = 'recomendado-${_detallesAbiertos++}';

  Product get _producto => widget.product;
  bool get _autenticado => context.read<AuthProvider>().isAuthenticated;
  String? get _usuarioId =>
      context.read<AuthProvider>().currentUser?['id']?.toString();

  @override
  void initState() {
    super.initState();
    PierLog.nav('→ ProductDetailScreen: ${_producto.nombre}');
    _cartAnimController =
        AnimationController(vsync: this, duration: AppMovimiento.enfasis);
    // Hunde, rebota y asienta en 1 (antes se quedaba al 108 % si el backend
    // rechazaba el alta y el detalle seguía abierto).
    _cartAnim = _cartAnimController.drive(AppMovimiento.pulso);
    unawaited(_vm.cargar(autenticado: _autenticado, usuarioId: _usuarioId));
    // Catálogo/promos: no-op si ya están cargados; las tarjetas de
    // recomendados los usan para precio con descuento y datos completos.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<ProductProvider>().cargarProductos());
    });
  }

  @override
  void dispose() {
    _cartAnimController.dispose();
    for (final c in _relatedCartControllers.values) {
      c.dispose();
    }
    _vm.dispose();
    super.dispose();
  }

  void _irALogin() => Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => const LoginScreen()));

  void _aviso(String texto,
      {required IconData icono, required Color color, int? segundos}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(icono, color: AppColors.textoSobreRelleno(color), size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: TextStyle(color: AppColors.textoSobreRelleno(color)))),
        ]),
        backgroundColor: color,
        duration: Duration(seconds: segundos ?? 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
  }

  void _error(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(mensaje, style: TextStyle(color: AppColors.textoSobreError)),
      backgroundColor: AppColors.error,
    ));
  }

  Future<void> _toggleFavorito() async {
    if (!_autenticado) {
      _irALogin();
      return;
    }
    final error = await _vm.alternarFavorito();
    if (error != null && mounted) _error(error);
  }

  Future<void> _toggleUtil(String resenaId) async {
    if (!_autenticado) {
      _irALogin();
      return;
    }
    final error = await _vm.alternarUtil(resenaId);
    if (error != null && mounted) _error(error);
  }

  /// «Reportar» la reseña de otro cliente (#407); sin sesión pide iniciarla.
  Future<void> _reportarResena(ResenaProducto resena) => abrirReporte(
        context,
        titulo: 'Reportar reseña',
        conSesion: _autenticado,
        enviar: (motivo, detalle) => _vm.reportar(resena, motivo, detalle),
        alIniciarSesion: _irALogin,
      );

  /// «Bloquear a este usuario» (#407), con confirmación.
  Future<void> _bloquearAutor(ResenaProducto resena) async {
    if (!await confirmarBloqueo(context, nombre: resena.autor)) return;
    await _vm.bloquear(resena);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(avisoBloqueado(resena.autor)),
        behavior: SnackBarBehavior.floating,
      ));
  }

  /// "Avísame" para producto agotado: registra el interés (demanda no
  /// atendida) y lo confirma. No requiere sesión, igual que en la web.
  void _avisarme() {
    _vm.avisarme();
    _aviso(
        'Anotamos tu interés en "${_producto.nombre}".',
        icono: LucideIcons.bellRing,
        color: AppColors.pierDoradoOscuro,
        segundos: 3);
  }

  /// Solo confirma y cierra si el backend aceptó el alta; si la rechaza
  /// (p. ej. stock) muestra el motivo y deja el detalle abierto.
  Future<void> _addToCart() async {
    if (!_autenticado) {
      _irALogin();
      return;
    }
    final cart = context.read<CartProvider>();
    final promociones = context.read<ProductProvider>();
    // agotado: el botón ya es "Avísame"; agregando: ya va un alta (#395).
    if (_producto.agotado || _agregando || cart.agregando(_producto.id)) {
      return;
    }
    double conPromocion(double precio) =>
        promociones.precioConDescuento(_producto.id, precio);
    // Bebida fría o caliente sin elegir: la misma hoja que en el catálogo,
    // con los precios del selector; lo elegido queda marcado (#395).
    if (_vm.pideTemperatura && _vm.temperatura == null) {
      final elegida = await mostrarHojaTemperatura(
        context,
        nombre: _producto.nombre,
        opciones: [
          for (final opcion in _vm.opcionesTemperatura)
            OpcionTemperatura(
                opcion.temperatura, conPromocion(opcion.precio)),
        ],
      );
      if (elegida == null || !mounted) return;
      _vm.elegirTemperatura(elegida);
    }
    final tamano = _vm.tamanoParaCarrito;
    final cantidad = _vm.cantidad;
    final temperatura = _vm.temperatura;
    PierLog.info('🛒 Agregando: ${_producto.nombre} ($tamano) x$cantidad');
    _agregando = true;
    // Con «reducir movimiento» el botón no rebota.
    if (!AppMovimiento.reducido(context)) {
      _cartAnimController.forward(from: 0).ignore();
    }
    // Si el backend acepta, la miniatura sale de este botón y vuela al
    // carrito antes del pop (la foto regresa sola a su tarjeta); mientras
    // responde, la insignia de la barra la espera en vez de rebotar.
    final error = await VueloAlCarrito.lanzarAlConfirmar(
      context,
      agregarConTemperatura(
        context,
        nombre: _producto.nombre,
        temperatura: temperatura,
        conPromocion: conPromocion,
        agregar: (t) => cart.addItem(_producto,
            quantity: cantidad, tamano: tamano, temperatura: t),
      ),
      imagenUrl: _producto.imagenUrl,
      origen: _botonAnadir,
    );
    _agregando = false;
    if (!mounted || altaSilenciosa(error)) return;
    if (error != null) {
      _error(error);
      return;
    }
    final sufijoTam = tamano == 'grande' ? ' (Grande)' : '';
    final sufijoTemp = switch (etiquetaTemperatura(temperatura,
        sinElegir: false)) {
      final etiqueta? => ' · $etiqueta',
      null => '',
    };
    _aviso('$cantidad × ${_producto.nombre}$sufijoTam$sufijoTemp agregado',
        icono: Icons.check_circle_rounded, color: AppColors.pierVerdeRelleno);
    Navigator.pop(context);
  }

  /// [boton] es el botón tocado en la tarjeta del recomendado: de ahí sale
  /// la miniatura que vuela al carrito si el backend acepta.
  Future<void> _addRelatedToCart(Product p, BuildContext boton) async {
    if (!_autenticado) {
      _irALogin();
      return;
    }
    final cart = context.read<CartProvider>();
    final promociones = context.read<ProductProvider>();
    // Ya va un alta de este producto (#395): ni otra alta ni rebote.
    if (cart.agregando(p.id)) return;
    PierLog.info('🛒 Agregando relacionado: ${p.nombre}');
    // El botón responde al toque, como «Añadir»; solo la miniatura espera a
    // que el backend acepte.
    _pulsoRecomendado(p.id);
    final error = await VueloAlCarrito.lanzarAlConfirmar(
      boton,
      agregarConTemperatura(
        context,
        nombre: p.nombre,
        conPromocion: (precio) => promociones.precioConDescuento(p.id, precio),
        agregar: (t) => cart.addItem(p, temperatura: t),
      ),
      imagenUrl: p.imagenUrl,
    );
    if (!mounted || altaSilenciosa(error)) return;
    if (error != null) {
      _error(error);
      return;
    }
    _aviso('${p.nombre} agregado',
        icono: Icons.check_circle_rounded,
        color: AppColors.pierVerdeRelleno,
        segundos: 2);
  }

  /// Pulso del «+» del recomendado [id]: hunde, rebota y asienta en 1 (antes
  /// el botón se quedaba al 130 %). La primera vez se repinta el detalle para
  /// que la tarjeta reciba su rebote. Con «reducir movimiento» no rebota.
  void _pulsoRecomendado(String id) {
    if (AppMovimiento.reducido(context)) return;
    var pulso = _relatedCartControllers[id];
    if (pulso == null) {
      final nuevo =
          AnimationController(vsync: this, duration: AppMovimiento.enfasis);
      setState(() {
        _relatedCartControllers[id] = nuevo;
        _relatedCartAnims[id] = nuevo.drive(AppMovimiento.pulso);
      });
      pulso = nuevo;
    }
    pulso.forward(from: 0).ignore();
  }

  Future<void> _compartir() async {
    if (_compartiendo) return;
    setState(() => _compartiendo = true);
    PierLog.info('Compartiendo: ${_producto.nombre}');
    final texto = _vm.textoParaCompartir;
    try {
      if (_producto.imagenUrl.isNotEmpty) {
        final response = await http
            .get(Uri.parse(_producto.imagenUrl))
            .timeout(const Duration(seconds: 5));
        final file = File('${Directory.systemTemp.path}/producto_compartido.jpg');
        await file.writeAsBytes(response.bodyBytes);
        await SharePlus.instance
            .share(ShareParams(files: [XFile(file.path)], text: texto));
      } else {
        await SharePlus.instance.share(ShareParams(text: texto));
      }
    } on Exception catch (e) {
      PierLog.error('Fallo compartir imagen: $e');
      await SharePlus.instance.share(ShareParams(text: texto));
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  /// Abre otra pantalla y al volver recarga reseñas (pudo escribir una).
  Future<void> _abrirYRecargar(Widget pantalla) async {
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => pantalla));
    if (mounted) await _vm.cargarDetalle();
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    // Reacciona a cambios de promociones y productos
    final promociones = context.watch<ProductProvider>();
    // Pago bloqueado: la nota arriba de la barra («Añadir» sigue; lo que
    // no se puede es pagar).
    final pagoBloqueado =
        context.watch<ComprasProvider?>()?.pagoBloqueado ?? false;

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.pierArena,
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: DetalleGaleria(
                producto: _producto,
                imagenes: _vm.imagenes,
                promociones: promociones,
                esFavorito: _vm.esFavorito,
                onFavorito: _toggleFavorito,
                onCompartir: _compartir,
                ambitoFoto: widget.ambitoFoto,
                grande: _vm.tieneTamanos && _vm.tamano == 1,
              ),
            ),
            SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.pierArena,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                  // La hoja se arma mientras la foto aterriza: cada bloque
                  // entra un escalón después del anterior (lo que queda
                  // abajo del pliegue ya no se anima al abrir).
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _entrada(0, 'encabezado', _encabezado()),
                      const SizedBox(height: 12),
                      _entrada(
                        1,
                        'titulo',
                        Text(
                          _producto.nombre,
                          style: const TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                              height: 1.2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      _entrada(2, 'precio', _precioYPromo(promociones)),
                      _entrada(
                        3,
                        'descripcion',
                        Text(
                          _producto.descripcion,
                          style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                              height: 1.5),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_vm.tieneTamanos)
                        _entrada(
                          4,
                          'tamanos',
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 28),
                              const Text('Selecciona el tamaño',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary)),
                              const SizedBox(height: 14),
                              DetalleSelectorTamano(
                                  viewModel: _vm, promociones: promociones),
                            ],
                          ),
                        ),
                      // Bebida fría o caliente (#395): nada elegido al
                      // entrar; «Añadir» sin elegir abre la hoja.
                      if (_vm.pideTemperatura)
                        _entrada(
                          4,
                          'temperatura',
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 28),
                              const Text('¿Cómo la quieres?',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary)),
                              const SizedBox(height: 14),
                              DetalleSelectorTemperatura(
                                  viewModel: _vm, promociones: promociones),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (pagoBloqueado && !_producto.agotado)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: AvisoPagoProximamente(),
                        ),
                      _entrada(
                        5,
                        'compra',
                        DetalleBarraCompra(
                          viewModel: _vm,
                          promociones: promociones,
                          animacion: _cartAnim,
                          onAgregar: _addToCart,
                          onAvisarme: _avisarme,
                          claveBoton: _botonAnadir,
                          agregando: context
                              .watch<CartProvider>()
                              .agregando(_producto.id),
                        ),
                        // La barra de compra llega con un pequeño pop.
                        escalaInicial: 0.96,
                      ),
                      ..._ingredientes(),
                      const SizedBox(height: 32),
                      DetalleResenas(
                        viewModel: _vm,
                        onEscribir: () => _abrirYRecargar(
                            CreateReviewScreen(product: _producto)),
                        onVerTodas: () => _abrirYRecargar(
                            ProductReviewsScreen(product: _producto)),
                        onUtil: _toggleUtil,
                        onReportar: (r) => unawaited(_reportarResena(r)),
                        onBloquear: (r) => unawaited(_bloquearAutor(r)),
                      ),
                      DetalleRecomendaciones(
                        recomendaciones: _vm.recomendaciones,
                        catalogo: promociones,
                        animaciones: _relatedCartAnims,
                        ambitoFoto: _ambitoRecomendados,
                        // push (no pushReplacement): atrás regresa al
                        // producto de origen. Con el mismo ámbito que la
                        // tarjeta, la foto vuela al nuevo detalle.
                        onAbrir: (p) => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => ProductDetailScreen(
                                    product: p,
                                    ambitoFoto: _ambitoRecomendados))),
                        onAgregar: _addRelatedToCart,
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Un bloque de la hoja de información: entra en el escalón [orden] cuando
  /// la página ya casi llegó, una sola vez (la Key lo mantiene aunque el
  /// detalle se repinte con cada cambio del ViewModel).
  Widget _entrada(int orden, String bloque, Widget hijo,
          {double escalaInicial = 1}) =>
      EntradaSuave(
        key: ValueKey<String>('detalle-$bloque'),
        orden: orden,
        retraso: AppMovimiento.trasEmpuje,
        escalaInicial: escalaInicial,
        child: hijo,
      );

  /// Categoría, tipo, sabor y calificación.
  Widget _encabezado() {
    final rating = _vm.rating;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Etiqueta(
          texto: _producto.categoria.toUpperCase(),
          fondo: AppColors.pierVerde.withValues(alpha: 0.1),
          color: AppColors.pierVerde,
          grosor: FontWeight.w800,
        ),
        // Chips de tipo y sabor (igual que la web)
        for (final extra in [_producto.tipo, _producto.sabor])
          if (extra != null && extra.isNotEmpty)
            _Etiqueta(
              texto: extra,
              fondo: AppColors.pierDorado.withValues(alpha: 0.12),
              color: AppColors.pierDoradoOscuro,
              grosor: FontWeight.w700,
            ),
        Row(children: [
          const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
          const SizedBox(width: 4),
          Text(
            rating > 0 ? rating.toStringAsFixed(1) : '—',
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary),
          ),
          const SizedBox(width: 4),
          Text('(${_vm.totalResenas})',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textSecondary)),
        ]),
      ],
    );
  }

  /// Precio con descuento (tachado el original) y badges del tipo de promo.
  /// Si las promociones llegan con el detalle ya abierto, el bloque abre su
  /// espacio y aparece en vez de empujar de golpe lo de abajo.
  Widget _precioYPromo(ProductProvider promociones) {
    final id = _producto.id;
    final tienePromo = promociones.tieneDescuento(id);
    return Aparicion(
      visible: tienePromo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: tienePromo ? _lineasDePrecio(promociones) : const [],
      ),
    );
  }

  List<Widget> _lineasDePrecio(ProductProvider promociones) {
    final id = _producto.id;
    final precioFinal = promociones.precioConDescuento(id, _producto.precio);
    return [
      Row(children: [
        Text('\$${precioFinal.toStringAsFixed(0)}',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Colors.red.shade600)),
        const SizedBox(width: 10),
        Text('\$${_producto.precio.toStringAsFixed(0)}',
            style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
                decoration: TextDecoration.lineThrough)),
      ]),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: badgeDeTipoPromo(
            promociones.promocionDeProducto(id), largo: true),
      ),
      const SizedBox(height: 8),
    ];
  }

  List<Widget> _ingredientes() {
    if (_producto.ingredientes.isEmpty) return const [];
    return [
      const SizedBox(height: 28),
      const Text('Ingredientes principales',
          style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary)),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _producto.ingredientes
            .map((ing) => Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.pierVerde.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.pierVerde.withValues(alpha: 0.2)),
                  ),
                  child: Text(ing,
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textoSobreTinte(AppColors.pierVerde,
                              alfa: 0.08),
                          fontWeight: FontWeight.w600)),
                ))
            .toList(),
      ),
    ];
  }
}

/// Chip pequeño del encabezado (categoría, tipo, sabor).
class _Etiqueta extends StatelessWidget {
  const _Etiqueta({
    required this.texto,
    required this.fondo,
    required this.color,
    required this.grosor,
  });

  final String texto;
  final Color fondo;
  final Color color;
  final FontWeight grosor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(texto,
          style: TextStyle(
              fontSize: 10,
              color: AppColors.textoSobre(
                  color, Color.alphaBlend(fondo, AppColors.pierArena)),
              fontWeight: grosor,
              letterSpacing: grosor == FontWeight.w800 ? 0.5 : null)),
    );
  }
}
