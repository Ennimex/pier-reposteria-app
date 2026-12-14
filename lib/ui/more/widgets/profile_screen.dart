// lib/ui/more/widgets/profile_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository.dart';
import 'package:pier_reposteria/domain/models/order_model.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/navigation_provider.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/foto_producto.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/edit_profile_screen.dart';
import 'package:pier_reposteria/ui/more/widgets/foto_perfil_editable.dart';
import 'package:pier_reposteria/ui/orders/widgets/orders_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';
import 'package:pier_reposteria/utils/logger.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; en la app la pantalla crea el suyo.
  const ProfileScreen({super.key, this.viewModel});

  final ProfileViewModel? viewModel;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Ámbito del Hero de las fotos del carrusel de favoritos (y del detalle que
  // abren): distinto de la etiqueta de siempre que usa Mis Favoritos.
  static const String _ambitoFavoritos = 'perfil';

  // El State es dueño del ViewModel (lo crea, lo carga y lo libera).
  late final ProfileViewModel _vm = widget.viewModel ??
      ProfileViewModel(
        favoritosRepo: context.read<FavoritosRepository>(),
        pedidosRepo: context.read<PedidosRepository>(),
      );

  @override
  void initState() {
    super.initState();
    PierLog.nav('→ ProfileScreen');
    unawaited(_vm.cargar());
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  // Vuelve a agregar los productos de un pedido al carrito y lleva al carrito.
  Future<void> _reordenar(String pedidoId) async {
    // Compras bloqueadas (2.6.2): la píldora ya no hace nada.
    if (context.read<ComprasProvider?>()?.bloqueadas ?? false) return;
    final cart = context.read<CartProvider>();
    final promociones = context.read<ProductProvider>();
    // Repite la temperatura; si el pedido no la tenía, la hoja pregunta
    // por esa bebida (#395).
    final resumen = await _vm.reordenar(
      pedidoId,
      agregar: (producto, cantidad, tamano, temperatura) async =>
          switch (await agregarConTemperatura(
            context,
            nombre: producto.nombre,
            temperatura: temperatura,
            conPromocion: (precio) =>
                promociones.precioConDescuento(producto.id, precio),
            agregar: (t) => cart.addItem(producto,
                quantity: cantidad, tamano: tamano, temperatura: t),
          )) {
            null => true,
            altaCancelada => null,
            _ => false,
          },
    );
    if (!mounted) return;

    switch (resumen.resultado) {
      // Cerrar la hoja «¿Caliente o fría?» no es una falla (#395).
      case ResultadoReorden.ocupado || ResultadoReorden.cancelado:
        return;
      case ResultadoReorden.sinProductos:
        _snack('No se pudieron cargar los productos del pedido');
      case ResultadoReorden.ningunoAgregado:
        _snack('No se pudieron agregar los productos');
      case ResultadoReorden.agregado || ResultadoReorden.parcial:
        _snack(
            resumen.resultado == ResultadoReorden.agregado
                ? 'Productos agregados al carrito'
                : 'Agregamos ${resumen.agregados} de ${resumen.total} productos',
            success: true);
        // Cierra el perfil y cambia a la pestaña Carrito (índice 2).
        Navigator.of(context).pop();
        context.read<NavigationProvider>().setSelectedIndex(2);
    }
  }

  void _snack(String msg, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: success ? AppColors.pierVerdeRelleno : AppColors.error,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
  }

  String _formatFechaPedido(DateTime fecha) {
    final dt = fecha.toLocal();
    final diff = DateTime.now().difference(dt);
    if (diff.inDays == 0) {
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return 'Hoy, $h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
    }
    const months = ['Ene','Feb','Mar','Abr','May','Jun',
                    'Jul','Ago','Sep','Oct','Nov','Dic'];
    return '${dt.day} ${months[dt.month - 1]}, ${dt.year}';
  }

  /// «1x Pastel», o «2x Pastel de..., 3x más» con varios productos.
  String _resumenPedido(List<OrderItem> items) {
    if (items.isEmpty) return 'Sin productos';
    final primero = items.first;
    if (items.length == 1) return '1x ${primero.nombre}';
    final corto = primero.nombre.split(' ').take(2).join(' ');
    return '${primero.cantidad}x $corto..., ${items.length - 1}x más';
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => _buildPantalla(context),
    );
  }

  /// «Editar perfil ›» bajo el saludo: nombre y teléfono (el avatar ahora
  /// cambia la foto). Con relleno, para que se pueda tocar con el dedo.
  Widget _enlaceEditarPerfil() => PresionEscala(
        escala: AppMovimiento.escalaPresionChica,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            PierLog.nav('→ EditProfileScreen');
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Editar perfil',
                  style: TextStyle(
                      fontSize: 13,
                      color: AppColors.pierVerde,
                      fontWeight: FontWeight.w600)),
              Icon(LucideIcons.chevronRight,
                  size: 16, color: AppColors.pierVerde),
            ]),
          ),
        ),
      );

  // AnimatedSize no acepta duración cero: «instantáneo» es un milisegundo.
  static const Duration _instante = Duration(milliseconds: 1);

  Widget _buildPantalla(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final favoritos = _vm.favoritos;
    final pedidos = _vm.pedidos;
    final user = auth.currentUser;
    final nombre = user?['nombre']?.toString() ?? '';
    final apellido = user?['apellido']?.toString() ?? '';
    final saludo =
        '$nombre ${apellido.isNotEmpty ? '${apellido[0]}.' : ''}'.trim();
    // La página llega con un push: sus bloques entran en cascada cuando ya
    // se deslizó casi toda (una sola vez).
    const retraso = AppMovimiento.trasEmpuje;
    final duracionTamano = AppMovimiento.reducido(context)
        ? _instante
        : AppMovimiento.media;

    return Scaffold(
      backgroundColor: AppColors.pierArena,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ── HEADER ────────────────────────────────────────
            SliverToBoxAdapter(
              child: EntradaSuave(
                retraso: retraso,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Mi Perfil',
                                style: TextStyle(
                                    fontFamily: 'Playfair Display',
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary)),
                            const SizedBox(height: 2),
                            Text('Hola, $saludo',
                                style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary)),
                            _enlaceEditarPerfil(),
                          ],
                        ),
                      ),
                      // Avatar con la insignia de cámara: cambia la foto
                      // de perfil (#345).
                      const FotoPerfilEditable(),
                    ],
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),

            // ── MIS FAVORITOS ─────────────────────────────────
            SliverToBoxAdapter(
              child: EntradaSuave(
                orden: 1,
                retraso: retraso,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Mis Favoritos',
                          style: TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary)),
                      PresionEscala(
                        escala: AppMovimiento.escalaPresionChica,
                        child: GestureDetector(
                          onTap: () {
                            PierLog.nav('→ FavoritesScreen');
                            Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const FavoritesScreen()));
                          },
                          child: Text('Ver todo',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.pierVerde,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            // Indicador → vacío o carrusel: fundido a través y el espacio
            // crece o se encoge con el contenido. Anclados arriba, como el
            // espacio: centrado, el indicador bajaría fuera del recorte al
            // cruzarse con el carrusel y el «vacío» brincaría al quedarse
            // solo.
            SliverToBoxAdapter(
              child: EntradaSuave(
                orden: 2,
                retraso: retraso,
                child: AnimatedSize(
                  duration: duracionTamano,
                  curve: AppMovimiento.curvaEnfasis,
                  alignment: AlignmentDirectional.topStart,
                  child: CambioAnimado(
                    tipo: TipoCambio.atravesar,
                    alineacion: AlignmentDirectional.topStart,
                    child: _vm.cargandoFavoritos
                        ? KeyedSubtree(
                            key: const ValueKey<String>('cargando'),
                            child: Center(
                                child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: CircularProgressIndicator(
                                  color: AppColors.pierVerde),
                            )),
                          )
                        : favoritos.isEmpty
                            ? const Padding(
                                key: ValueKey<String>('vacio'),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 20),
                                child: Text('Sin favoritos aún',
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 14)),
                              )
                            : KeyedSubtree(
                                key: const ValueKey<String>('favoritos'),
                                child: _carruselFavoritos(favoritos),
                              ),
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 28)),

            // ── HISTORIAL DE PEDIDOS ──────────────────────────
            SliverToBoxAdapter(
              child: EntradaSuave(
                orden: 3,
                retraso: retraso,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Historial de Pedidos',
                          style: TextStyle(
                              fontFamily: 'Playfair Display',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary)),
                      PresionEscala(
                        escala: AppMovimiento.escalaPresionChica,
                        child: GestureDetector(
                          onTap: () {
                            PierLog.nav('→ OrdersScreen');
                            Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const OrdersScreen()));
                          },
                          child: const Icon(LucideIcons.history,
                              color: AppColors.textSecondary, size: 22),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),

            if (_vm.cargandoPedidos)
              SliverToBoxAdapter(
                child: EntradaSuave(
                  orden: 4,
                  retraso: retraso,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: CircularProgressIndicator(
                          color: AppColors.pierVerde),
                    ),
                  ),
                ),
              )
            else if (pedidos.isEmpty)
              // Con su propia Key: llega cuando el indicador se va (no hereda
              // el estado de la entrada del indicador) y sube en ese momento.
              const SliverToBoxAdapter(
                child: EntradaSuave(
                  key: ValueKey<String>('sin-pedidos'),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text('Sin pedidos aún',
                        style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14)),
                  ),
                ),
              )
            else
              // Las tarjetas llegan en cascada la primera vez (cada pedido
              // entra una sola vez aunque la lista se reconstruya).
              AmbitoEntradas(
                child: SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final p = pedidos[i];
                        final items = p.items;
                        final imagen = items.isNotEmpty
                            ? items.first.imagenUrl ?? ''
                            : '';
                        return EntradaSuave(
                          key: ValueKey<String>(p.id),
                          id: p.id,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildPedidoCard(
                              numero: p.numero,
                              fecha: _formatFechaPedido(p.createdAt),
                              estadoTexto: p.statusText,
                              estadoColor: p.statusColor,
                              resumen: _resumenPedido(items),
                              total: p.total,
                              imagenUrl: imagen,
                              reordenando: _vm.reordenandoId == p.id,
                              onReordenar: () => _reordenar(p.id),
                            ),
                          ),
                        );
                      },
                      childCount: pedidos.take(5).length,
                    ),
                  ),
                ),
              ),

          ],
        ),
      ),
    );
  }

  /// Carrusel de hasta 5 favoritos: las tarjetas llegan desde la derecha en
  /// cascada (una sola vez) y la foto vuela al detalle del producto. Usa su
  /// propio ámbito de Hero: Mis Favoritos (que se abre desde aquí) usa la
  /// etiqueta de siempre, y con la misma, al regresar de Favoritos todas sus
  /// fotos volarían de la cuadrícula al carrusel.
  Widget _carruselFavoritos(List<Product> favoritos) {
    return SizedBox(
      height: 160,
      child: AmbitoEntradas(
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
          // ✅ FIX: (_, i) en lugar de (_, _)
          separatorBuilder: (_, i) => const SizedBox(width: 12),
          itemCount: favoritos.take(5).length,
          itemBuilder: (context, i) {
            final p = favoritos[i];
            return EntradaSuave(
              key: ValueKey<String>(p.id),
              id: p.id,
              desplazamiento: const Offset(AppMovimiento.distanciaLarga, 0),
              child: PresionEscala(
                child: GestureDetector(
                  onTap: () {
                    PierLog.nav('→ ProductDetailScreen: ${p.nombre}');
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(
                              product: p,
                              ambitoFoto: _ambitoFavoritos,
                              esFavorito: true)),
                    );
                  },
                  child: SizedBox(
                    width: 120,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: FotoProductoHero(
                            productoId: p.id,
                            imagenUrl: p.imagenUrl,
                            ambito: _ambitoFavoritos,
                            radio: BorderRadius.circular(12),
                            // ✅ FIX: (_, e, __) en lugar de (_, _, _)
                            child: FotoDeTarjeta(
                              p.imagenUrl,
                              width: 120,
                              height: 100,
                              errorBuilder: (_, e, _) => Container(
                                width: 120,
                                height: 100,
                                color: AppColors.pierArena,
                                child: Icon(LucideIcons.cake,
                                    color: AppColors.pierVerde),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(p.nombre,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Row(children: [
                          Text('\$${p.precio.toStringAsFixed(0)}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.pierVerde,
                                  fontWeight: FontWeight.w700)),
                          const Spacer(),
                          const Icon(Icons.favorite_rounded,
                              color: Colors.red, size: 14),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPedidoCard({
    required String numero,
    required String fecha,
    required String estadoTexto,
    required Color estadoColor,
    required String resumen,
    required double total,
    required String imagenUrl,
    required bool reordenando,
    required VoidCallback onReordenar,
  }) {
    // Compras bloqueadas (2.6.2): «Reordenar» se ve, deshabilitada y con
    // «Próximamente».
    final bloqueado =
        context.watch<ComprasProvider?>()?.bloqueadas ?? false;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(children: [
            Text(numero,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: estadoColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(estadoTexto,
                  style: TextStyle(
                      fontSize: 11,
                      color: estadoColor,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(fecha,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ),
        ),
        Divider(
            height: 20,
            color: AppColors.textSecondary.withValues(alpha: 0.12)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: imagenUrl.isNotEmpty
                  ? Image.network(imagenUrl,
                      width: 48, height: 48,
                      fit: BoxFit.cover,
                      // ✅ FIX: (_, e, __)
                      errorBuilder: (_, e, _) =>
                          _imagePlaceholder())
                  : _imagePlaceholder(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(resumen,
                      style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text('\$${total.toStringAsFixed(0)}',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.pierVerde)),
                ],
              ),
            ),
            // La píldora se hunde al tocarla (mientras reordena no recibe el
            // toque: no se hunde); el ícono y el texto cambian en sitio y su
            // ancho se ajusta sin saltos.
            Semantics(
              container: true,
              button: true,
              enabled: !reordenando && !bloqueado,
              child: IgnorePointer(
              ignoring: reordenando || bloqueado,
              child: PresionEscala(
                escala: AppMovimiento.escalaPresionChica,
                child: GestureDetector(
                  onTap: reordenando || bloqueado ? null : onReordenar,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.textSecondary
                              .withValues(alpha: 0.25)),
                    ),
                    child: AnimatedSize(
                      duration: AppMovimiento.reducido(context)
                          ? _instante
                          : AppMovimiento.corta,
                      curve: AppMovimiento.curvaEnfasis,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CambioAnimado(
                            tipo: TipoCambio.escalar,
                            alineacion: Alignment.center,
                            child: reordenando
                                ? SizedBox(
                                    key: const ValueKey<String>('cargando'),
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.pierVerde),
                                  )
                                : Icon(
                                    bloqueado
                                        ? LucideIcons.clock
                                        : LucideIcons.rotateCcw,
                                    key: ValueKey<String>(bloqueado
                                        ? 'proximamente'
                                        : 'reordenar'),
                                    size: 14,
                                    color: AppColors.textSecondary),
                          ),
                          const SizedBox(width: 4),
                          CambioAnimado(
                            child: Text(
                                reordenando
                                    ? 'Agregando…'
                                    : bloqueado
                                        ? ComprasProvider.proximamente
                                        : 'Reordenar',
                                key: ValueKey<String>(reordenando
                                    ? 'agregando'
                                    : bloqueado
                                        ? 'proximamente'
                                        : 'reordenar'),
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _imagePlaceholder() => Container(
        width: 48, height: 48,
        decoration: BoxDecoration(
          color: AppColors.pierArena,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(LucideIcons.image,
            color: AppColors.textSecondary, size: 22),
      );
}
