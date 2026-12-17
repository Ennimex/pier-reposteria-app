// lib/ui/reviews/widgets/my_reviews_screen.dart
//
// Movimiento: el contador del encabezado aparece con un pop y su número
// rueda; del indicador a las reseñas (o al estado vacío) con un fundido a
// través; las tarjetas entran en cascada una sola vez (recargar o volver con
// scroll no la repite), sus fotos aparecen con fundido y, si una reseña
// cambia al recargar (editada, respondida, aprobada), su tarjeta ajusta el
// alto, el estado cambia de color en sitio y un aro dorado señala cuál fue.
// La hoja de edición sube con la curva de la casa, su contenido entra en
// cascada y sus estrellas dan pop.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository.dart';
import 'package:pier_reposteria/domain/models/mi_resena.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/app_dimensions.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/public/widgets/movimiento_contenido.dart';
import 'package:pier_reposteria/ui/reviews/view_model/create_review_view_model.dart';
import 'package:pier_reposteria/ui/reviews/view_model/my_reviews_view_model.dart';
import 'package:pier_reposteria/utils/logger.dart';
import 'package:provider/provider.dart';

class MyReviewsScreen extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; en la app la pantalla crea el suyo.
  const MyReviewsScreen({super.key, this.viewModel});

  final MyReviewsViewModel? viewModel;

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

/// Lo que una tarjeta muestra de su reseña: calificación, título,
/// comentario, estado, respuesta de Pier y motivo de rechazo.
typedef _Firma = (double, String, String, EstadoResena, String?, String?);

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  // El State es dueño del ViewModel (lo crea, lo carga y lo libera).
  late final MyReviewsViewModel _vm =
      widget.viewModel ?? MyReviewsViewModel(repo: context.read<ResenasRepository>());

  // Lo que mostraba cada reseña la última vez: si al recargar una cambia en
  // sitio (editada, respondida, aprobada), su tarjeta trae el aro dorado una
  // vez. Solo de la vista: el ViewModel no cambia.
  final Map<String, _Firma> _firmas = {};
  final Map<String, int> _cambios = {};
  List<MiResena>? _listaAnotada;

  /// Anota la lista que llegó y cuenta un cambio por cada reseña ya vista
  /// cuyo contenido es otro (las nuevas no cuentan: no cambiaron en sitio).
  void _anotarCambios(List<MiResena> resenas) {
    if (identical(resenas, _listaAnotada)) return;
    _listaAnotada = resenas;
    for (final r in resenas) {
      final firma = _firma(r);
      final antes = _firmas[r.id];
      _firmas[r.id] = firma;
      if (antes != null && antes != firma) {
        _cambios[r.id] = (_cambios[r.id] ?? 0) + 1;
      }
    }
  }

  static _Firma _firma(MiResena r) => (
        r.rating,
        r.titulo,
        r.comentario,
        r.estado,
        r.respuestaNegocio,
        r.motivoRechazo,
      );

  @override
  void initState() {
    super.initState();
    PierLog.nav('→ MyReviewsScreen');
    unawaited(_vm.cargar());
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _editarResena(MiResena r) async {
    final cambios = await showModalBottomSheet<_CambiosResena>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: AppMovimiento.estiloHoja(context),
      builder: (_) => _EditarResenaSheet(resena: r),
    );
    if (cambios == null || !mounted) return;
    final mensaje = await _vm.editar(
      r,
      rating: cambios.rating,
      titulo: cambios.titulo,
      comentario: cambios.comentario,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje)),
    );
  }

  String _formatFecha(DateTime? dt) {
    if (dt == null) return '';
    const months = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    return '${dt.day} ${months[dt.month - 1]}, ${dt.year}';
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

  Widget _buildPantalla(BuildContext context) {
    final resenas = _vm.resenas;
    final cargando = _vm.cargando;
    // Lo que se arma durante el push espera a que llegue la página; lo que
    // llega después entra de inmediato.
    final espera = esperaDePagina(context);
    final Widget cuerpo;
    if (cargando) {
      cuerpo = KeyedSubtree(
        key: const ValueKey('cargando'),
        child: Center(
            child: CircularProgressIndicator(color: AppColors.pierVerde)),
      );
    } else if (resenas.isEmpty) {
      cuerpo = KeyedSubtree(
        key: const ValueKey('vacio'),
        child: _buildEmptyState(espera),
      );
    } else {
      _anotarCambios(resenas);
      cuerpo = KeyedSubtree(
        key: const ValueKey('lista'),
        child: RefreshIndicator(
          onRefresh: () => _vm.cargar(silenciosa: true),
          color: AppColors.pierVerde,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            itemCount: resenas.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            // Cada reseña entra una sola vez, en cascada con las que
            // llegan juntas; la que cambia al recargar (p. ej. la que se
            // acaba de editar) trae el aro dorado cuando se acomoda.
            itemBuilder: (context, i) => EntradaSuave(
              key: ValueKey<String>(resenas[i].id),
              id: resenas[i].id,
              retraso: espera,
              child: ResaltadoUnaVez(
                activo: false,
                disparo: _cambios[resenas[i].id],
                radio: BorderRadius.circular(16),
                child: _buildCard(resenas[i]),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.pierArena,
      body: SafeArea(
        child: Column(
          children: [
            // ── HEADER ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  PresionEscala(
                    escala: AppMovimiento.escalaPresionChica,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2))
                          ],
                        ),
                        child: const Icon(LucideIcons.chevronLeft,
                            size: 16, color: AppColors.textPrimary),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Text('Mis Reseñas',
                      style: TextStyle(
                          fontFamily: 'Playfair Display',
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary)),
                  const Spacer(),
                  // El contador aparece con un pop y su número rueda si
                  // cambia al recargar.
                  if (!cargando && resenas.isNotEmpty)
                    PopAlEntrar(
                      retraso: espera,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.pierVerde.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: CuentaRodante(
                            valor: resenas.length,
                            estilo: TextStyle(
                                fontSize: 13,
                                color: AppColors.textoSobreTinte(AppColors.pierVerde),
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Indicador, vacío o lista cambian con un fundido a través; el
            // ámbito queda afuera para que recargar no repita las entradas.
            Expanded(
              child: AmbitoEntradas(
                child: CambioAnimado(tipo: TipoCambio.atravesar, child: cuerpo),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(MiResena r) {
    final rating = r.rating;
    final titulo = r.titulo;
    final comentario = r.comentario;
    final productoNombre = r.productoNombre;
    final productoImagen = r.productoImagen;
    final respuesta = r.respuestaNegocio;
    final motivo = r.motivoRechazo;

    final (estadoColor, estadoLabel, estadoIcon) = switch (r.estado) {
      EstadoResena.aprobada => (
          AppColors.pierVerde,
          'Publicada',
          Icons.check_circle_rounded,
        ),
      EstadoResena.rechazada => (
          Colors.red.shade400,
          'Rechazada',
          LucideIcons.circleX,
        ),
      EstadoResena.enRevision => (
          Colors.orange.shade400,
          'En revisión',
          LucideIcons.hourglass,
        ),
    };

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── PRODUCTO ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: productoImagen.isNotEmpty
                      ? Image.network(
                          productoImagen,
                          width: 52, height: 52,
                          fit: BoxFit.cover,
                          frameBuilder: (_, foto, cuadro, sincrona) =>
                              FotoAlLlegar(
                                  foto: foto,
                                  cuadro: cuadro,
                                  sincrona: sincrona),
                          errorBuilder: (_, _, _) =>
                              _productoPlaceholder(),
                        )
                      : _productoPlaceholder(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(productoNombre,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.textPrimary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 3),
                      Text(_formatFecha(r.creadaEn),
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                // Si el estado cambia al recargar (en revisión → publicada),
                // el chip pasa al nuevo color y su contenido cambia en sitio.
                AnimatedContainer(
                  duration: AppMovimiento.duracion(context, AppMovimiento.corta),
                  curve: AppMovimiento.curvaEstandar,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: estadoColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: TamanoSuave(
                    alineacion: AlignmentDirectional.centerEnd,
                    child: CambioAnimado(
                      alineacion: Alignment.center,
                      child: Row(
                          key: ValueKey(r.estado),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(estadoIcon, size: 12, color: AppColors.textoSobreTinte(estadoColor)),
                            const SizedBox(width: 4),
                            Text(estadoLabel,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textoSobreTinte(estadoColor),
                                    fontWeight: FontWeight.w600)),
                          ]),
                    ),
                  ),
                ),
                PresionEscala(
                  escala: AppMovimiento.escalaPresionChica,
                  child: GestureDetector(
                    onTap: () => _editarResena(r),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, top: 4, bottom: 4),
                      child: Icon(LucideIcons.pencil,
                          size: 18, color: AppColors.pierVerde),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: Colors.grey.withValues(alpha: 0.1)),

          // ── CALIFICACIÓN + CONTENIDO ──────────────────────────
          // Si al recargar cambia (editada, respondida), la tarjeta ajusta
          // su alto con suavidad en vez de saltar.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: TamanoSuave(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    ...List.generate(
                        5,
                        (i) => Icon(
                              i < rating.round()
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              size: 18,
                              color: i < rating.round()
                                  ? Colors.amber
                                  : Colors.grey[300],
                            )),
                    const SizedBox(width: 8),
                    Text(rating.toStringAsFixed(1),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary)),
                  ]),
                  if (titulo.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(titulo,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textPrimary)),
                  ],
                  const SizedBox(height: 6),
                  Text(comentario,
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                          height: 1.4)),

                  // Respuesta del negocio
                  if (respuesta != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.pierArena,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.pierDorado
                                .withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Text('✦ ',
                                style: TextStyle(
                                    color: AppColors.textoSobre(AppColors.pierDorado,
                                        Color.alphaBlend(
                                        AppColors.pierDorado.withValues(alpha: 0.1),
                                        AppColors.pierArena)),
                                    fontSize: 12)),
                            Text('Respuesta de Pier',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textoSobre(AppColors.pierDoradoOscuro,
                                        Color.alphaBlend(
                                        AppColors.pierDorado.withValues(alpha: 0.1),
                                        AppColors.pierArena)))),
                          ]),
                          const SizedBox(height: 4),
                          Text(respuesta,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[700],
                                  height: 1.4)),
                        ],
                      ),
                    ),
                  ],

                  // Motivo de rechazo
                  if (r.estado == EstadoResena.rechazada &&
                      motivo != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.red.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(LucideIcons.info,
                              size: 14, color: Colors.red.shade400),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(motivo,
                                style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textoSobre(
                                        Colors.red.shade400,
                                        Color.alphaBlend(
                                            Colors.red.withValues(alpha: 0.05),
                                            AppColors.pierArena)),
                                    height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productoPlaceholder() => Container(
        width: 52, height: 52,
        decoration: BoxDecoration(
          color: AppColors.pierArena,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(LucideIcons.cake,
            color: AppColors.pierVerde, size: 24),
      );

  // El círculo crece apenas mientras aparece y los textos suben detrás de
  // él; una sola vez (una recarga no lo repite).
  Widget _buildEmptyState(Duration espera) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          EntradaSuave(
            id: 'vacio-icono',
            retraso: espera,
            escalaInicial: 0.85,
            child: Container(
              width: 100, height: 100,
              decoration: BoxDecoration(
                color: AppColors.pierVerde.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(LucideIcons.messageSquare,
                  size: 46,
                  color: AppColors.pierVerde.withValues(alpha: 0.5)),
            ),
          ),
          const SizedBox(height: 20),
          EntradaSuave(
            id: 'vacio-titulo',
            retraso: espera,
            child: const Text('Sin reseñas aún',
                style: TextStyle(
                    fontFamily: 'Playfair Display',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
          ),
          const SizedBox(height: 8),
          EntradaSuave(
            id: 'vacio-texto',
            retraso: espera,
            child: Text(
              'Cuando compres y califiques un producto\naparecerá aquí.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: Colors.grey[500]),
            ),
          ),
        ],
      ),
    );
  }
}

// ── HOJA DE EDICIÓN DE RESEÑA ──────────────────────────────────────
/// Lo capturado en la hoja; null si se canceló.
typedef _CambiosResena = ({int rating, String titulo, String comentario});

class _EditarResenaSheet extends StatefulWidget {
  const _EditarResenaSheet({required this.resena});

  final MiResena resena;

  @override
  State<_EditarResenaSheet> createState() => _EditarResenaSheetState();
}

class _EditarResenaSheetState extends State<_EditarResenaSheet> {
  late int _rating;
  late final TextEditingController _tituloCtrl;
  late final TextEditingController _comentarioCtrl;

  @override
  void initState() {
    super.initState();
    _rating = widget.resena.estrellas.clamp(1, 5);
    _tituloCtrl = TextEditingController(text: widget.resena.titulo);
    _comentarioCtrl = TextEditingController(text: widget.resena.comentario);
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _comentarioCtrl.dispose();
    super.dispose();
  }

  void _guardar() {
    final comentario = _comentarioCtrl.text.trim();
    // El mismo mínimo que al escribirla (#42).
    if (comentario.length < CreateReviewViewModel.minimoComentario) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('El comentario debe tener al menos '
                '${CreateReviewViewModel.minimoComentario} caracteres')),
      );
      return;
    }
    Navigator.pop<_CambiosResena>(context, (
      rating: _rating,
      titulo: _tituloCtrl.text.trim(),
      comentario: comentario,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final productoNombre = widget.resena.productoNombre;
    // El contenido sube en cascada mientras la hoja llega (se lee al
    // montarse: el teclado no lo repite).
    final espera = esperaDePagina(context);
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppDimensions.radiusXl)),
        ),
        padding: const EdgeInsets.fromLTRB(
            AppDimensions.space20, AppDimensions.space12,
            AppDimensions.space20, AppDimensions.space24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textSecondary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            EntradaSuave(
              retraso: espera,
              child: const Text('Editar reseña',
                  style: TextStyle(
                      fontFamily: 'Playfair Display',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary)),
            ),
            if (productoNombre.isNotEmpty) ...[
              const SizedBox(height: 2),
              EntradaSuave(
                retraso: espera,
                child: Text(productoNombre,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ),
            ],
            const SizedBox(height: AppDimensions.space16),
            // Las estrellas que se encienden dan un pop en fila (el ícono
            // cambia al instante; solo se mueve).
            EntradaSuave(
              orden: 1,
              retraso: espera,
              child: Row(
                children: List.generate(5, (i) {
                  final filled = i < _rating;
                  return GestureDetector(
                    onTap: () => setState(() => _rating = i + 1),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: EstrellaAnimada(
                        indice: i,
                        calificacion: _rating,
                        child: Icon(
                          filled
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 34,
                          color: filled ? Colors.amber : Colors.grey[300],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: AppDimensions.space16),
            EntradaSuave(
              orden: 2,
              retraso: espera,
              child: TextField(
                controller: _tituloCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    hintText: 'Título (opcional)'),
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            EntradaSuave(
              orden: 3,
              retraso: espera,
              child: TextField(
                controller: _comentarioCtrl,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    hintText: 'Tu comentario'),
              ),
            ),
            const SizedBox(height: AppDimensions.space20),
            EntradaSuave(
              orden: 4,
              retraso: espera,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: AppDimensions.space12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _guardar,
                      child: const Text('Guardar'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
