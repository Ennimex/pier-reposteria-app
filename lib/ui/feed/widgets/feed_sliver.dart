// lib/ui/feed/widgets/feed_sliver.dart
//
// «Novedades de Pier» completas (#132), en su pantalla (#175): las
// publicaciones con las promociones intercaladas y, al acabarse, las
// sugerencias; abajo, cargando más, el error para reintentar o «Ya viste todo
// por hoy». «Me encanta» y los comentarios se manejan en PublicacionDelFeed
// (#133), que también usa el Inicio. NovedadesScreen pide más páginas al
// acercarse al final.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/publicacion.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/cargando_alta.dart';
import 'package:pier_reposteria/ui/core/ui/foto_producto.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_reporte.dart';
import 'package:pier_reposteria/ui/core/ui/pie_de_lista.dart';
import 'package:pier_reposteria/ui/feed/view_model/feed_view_model.dart';
import 'package:pier_reposteria/ui/feed/widgets/comentarios_sheet.dart';
import 'package:pier_reposteria/ui/feed/widgets/tarjeta_publicacion.dart';
import 'package:pier_reposteria/utils/moneda.dart';
import 'package:provider/provider.dart';

/// Agrega [producto] (tamaño chico) al carrito con [precio] de referencia.
typedef AgregarAlCarrito =
    Future<void> Function(Product producto, double precio);

class FeedSliver extends StatelessWidget {
  const FeedSliver({
    required this.viewModel,
    required this.alAgregar,
    super.key,
  });

  final FeedViewModel viewModel;
  final AgregarAlCarrito alAgregar;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final vm = viewModel;
      final elementos = vm.elementos;
      return SliverMainAxisGroup(
        slivers: [
          if (vm.sinPublicaciones)
            const SliverToBoxAdapter(child: AvisoFeed.sinPublicaciones()),
          SliverList.builder(
            itemCount: elementos.length,
            itemBuilder: (_, i) => switch (elementos[i]) {
              ElementoPublicacion(:final publicacion) =>
                PublicacionDelFeed(publicacion, feed: vm),
              ElementoPromocion(:final promocion) => _TarjetaPromocion(
                promocion,
                alAgregar,
              ),
              ElementoSugerencias(:final productos, :final primero) =>
                _BloqueSugerencias(productos, alAgregar, primero: primero),
            },
          ),
          SliverToBoxAdapter(child: _Pie(vm)),
        ],
      );
    },
  );
}

/// Una publicación con «Me encanta» y sus comentarios conectados a [feed]:
/// la misma en el Inicio y en Novedades.
class PublicacionDelFeed extends StatelessWidget {
  const PublicacionDelFeed(this.publicacion, {required this.feed, super.key});

  final Publicacion publicacion;
  final FeedViewModel feed;

  /// Pone o quita «Me encanta»; si algo falló lo avisa.
  Future<void> _meEncanta(BuildContext context) async {
    final avisos = ScaffoldMessenger.of(context);
    final aviso = await feed.alternarMeEncanta(publicacion.id);
    if (aviso == null) return;
    avisos.showSnackBar(
      SnackBar(
        content: Text(aviso, style: TextStyle(color: AppColors.textoSobreError)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TarjetaPublicacion(
    publicacion,
    alMeEncanta: () => unawaited(_meEncanta(context)),
    alComentar: () => unawaited(
      abrirComentarios(
        context,
        publicacionId: publicacion.id,
        feed: feed,
      ),
    ),
    // «Reportar» solo en los comentarios de otros clientes (#328, #407).
    // Siempre hay sesión: el servidor solo dice «no es tuyo» con ella.
    alReportarDe: (c) => feed.puedeReportar(c)
        ? () => unawaited(
            abrirReporte(
              context,
              titulo: 'Reportar comentario',
              enviar: (motivo, detalle) =>
                  feed.reportarComentario(c, motivo, detalle),
            ),
          )
        : null,
  );
}

/// «Novedades de Pier» y, si hay [alVerTodo], el enlace «Ver todo».
class TituloNovedades extends StatelessWidget {
  const TituloNovedades({this.alVerTodo, super.key});

  final VoidCallback? alVerTodo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
    child: Row(
      children: [
        Icon(LucideIcons.sparkles, size: 20, color: AppColors.pierVerde),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Novedades de Pier',
            style: TextStyle(
              fontFamily: 'Playfair Display',
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (alVerTodo != null)
          TextButton(
            onPressed: alVerTodo,
            child: Text(
              'Ver todo',
              style: TextStyle(
                color: AppColors.pierVerde,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Abajo del feed: primera carga, error, cargando más o fin.
class _Pie extends StatelessWidget {
  const _Pie(this.vm);

  final FeedViewModel vm;

  @override
  Widget build(BuildContext context) {
    if (vm.cargando || vm.cargandoMas) return const CargandoMas();
    if (!vm.iniciado && vm.error != null) return AvisoFeed.errorAlCargar(vm);
    if (vm.errorMas != null) {
      return AvisoDeLista.noCargaronMas(
        detalle: vm.errorMas,
        alReintentar: () => unawaited(vm.cargarMas()),
      );
    }
    if (vm.iniciado && vm.fase == FaseFeed.fin) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: Text(
            'Ya viste todo por hoy',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}

/// Avisos del feed, con el aspecto de los de cualquier lista
/// ([AvisoDeLista], #283).
class AvisoFeed extends AvisoDeLista {
  /// La repostería aún no ha publicado nada.
  const AvisoFeed.sinPublicaciones({super.key})
    : super(
        icono: LucideIcons.cakeSlice,
        titulo: 'Aún no hay publicaciones',
        detalle:
            'Muy pronto verás aquí lo nuevo de Pier: '
            'pasteles recién salidos del horno, novedades y '
            'promociones.',
      );

  /// No llegó la primera página de [vm]: el motivo y «Reintentar».
  AvisoFeed.errorAlCargar(FeedViewModel vm, {super.key})
    : super(
        icono: LucideIcons.circleAlert,
        titulo: 'No pudimos cargar las publicaciones',
        detalle: vm.error,
        accion: () => unawaited(vm.cargar()),
      );
}

/// Promoción intercalada: foto, título, precio con descuento y «Agregar».
class _TarjetaPromocion extends StatelessWidget {
  const _TarjetaPromocion(this.promocion, this.alAgregar);

  final PromocionFeed promocion;
  final AgregarAlCarrito alAgregar;

  @override
  Widget build(BuildContext context) {
    final p = promocion;
    final conDescuento = p.precioPromocion < p.precioNormal;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.pierDorado.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          SizedBox(
            width: 120,
            height: 140,
            child: _FotoDeProducto(p.imagenUrl),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.etiqueta ?? 'Promoción',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.pierDoradoOscuro,
                    ),
                  ),
                  Text(
                    p.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  if (p.subtitulo case final subtitulo?)
                    Text(
                      subtitulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        moneda(p.precioPromocion),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.pierVerde,
                        ),
                      ),
                      if (conDescuento)
                        Text(
                          moneda(p.precioNormal),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      if (p.descuentoPorcentaje case final d? when conDescuento)
                        Text(
                          '-$d %',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  BotonAgregar(
                    productoId: p.comoProducto.id,
                    alTocar: () => alAgregar(p.comoProducto, p.precioPromocion),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// «Te podría gustar»: rejilla de productos sugeridos con su motivo.
class _BloqueSugerencias extends StatelessWidget {
  const _BloqueSugerencias(
    this.productos,
    this.alAgregar, {
    required this.primero,
  });

  final List<ProductoSugerido> productos;
  final bool primero;
  final AgregarAlCarrito alAgregar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (primero)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text(
              'Te podría gustar',
              style: TextStyle(
                fontFamily: 'Playfair Display',
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.62,
          children: [
            for (final s in productos) _TarjetaSugerido(s, alAgregar),
          ],
        ),
      ],
    ),
  );
}

class _TarjetaSugerido extends StatelessWidget {
  const _TarjetaSugerido(this.producto, this.alAgregar);

  final ProductoSugerido producto;
  final AgregarAlCarrito alAgregar;

  @override
  Widget build(BuildContext context) {
    final s = producto;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox.expand(child: _FotoDeProducto(s.imagenUrl)),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  s.motivo,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  moneda(s.precioChico),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.pierVerde,
                  ),
                ),
                const SizedBox(height: 4),
                BotonAgregar(
                  productoId: s.comoProducto.id,
                  alTocar: () => alAgregar(s.comoProducto, s.precioChico),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto de un producto en las promociones y las sugerencias: la de las
/// tarjetas del catálogo (reducida y guardada en el teléfono, #267) y, si no
/// tiene o no llega, el mismo pastelito del catálogo. Con ImagenFeed (la de
/// las publicaciones) salía la imagen rota (#310).
class _FotoDeProducto extends StatelessWidget {
  const _FotoDeProducto(this.url);

  final String url;

  @override
  Widget build(BuildContext context) => FotoDeTarjeta(
    url,
    errorBuilder: (_, _, _) => ColoredBox(
      color: AppColors.pierArena,
      child: Center(
        child: Icon(LucideIcons.cake, color: AppColors.pierVerde, size: 36),
      ),
    ),
  );
}

/// «Agregar» que se deshabilita mientras se agrega (sin dobles toques).
class BotonAgregar extends StatefulWidget {
  const BotonAgregar({
    required this.productoId,
    required this.alTocar,
    super.key,
  });

  /// Si el carrito ya está agregando este producto (desde otra tarjeta),
  /// el botón también espera (#395).
  final String productoId;

  final Future<void> Function() alTocar;

  @override
  State<BotonAgregar> createState() => _BotonAgregarState();
}

class _BotonAgregarState extends State<BotonAgregar> {
  bool _agregando = false;

  Future<void> _agregar() async {
    setState(() => _agregando = true);
    await widget.alTocar();
    if (mounted) setState(() => _agregando = false);
  }

  @override
  Widget build(BuildContext context) {
    final enCurso = _agregando ||
        context.select<CartProvider, bool>(
            (c) => c.agregando(widget.productoId));
    return SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: enCurso ? null : () => unawaited(_agregar()),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pierVerdeRelleno,
        minimumSize: const Size(0, 36),
        padding: EdgeInsets.zero,
      ),
      // Mientras va el alta, muestra que está cargando (#395).
      child: enCurso
          ? const CargandoAlta(tamano: 16)
          : const Text('Agregar'),
    ),
  );
  }
}
