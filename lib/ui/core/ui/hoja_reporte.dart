// lib/ui/core/ui/hoja_reporte.dart
//
// «Reportar» dentro de la app (#407), en las reseñas y en los comentarios
// de Novedades: una hoja con los cinco motivos del backend y un detalle
// opcional. Al enviarlo se cierra y dice «Gracias, el equipo lo revisará.»;
// si ya lo había reportado, lo dice; si falla, el aviso queda en la hoja
// para intentarlo de nuevo. Sin sesión no se abre: un diálogo pide iniciar
// sesión. Es un diálogo y no un aviso con botón porque desde Flutter 3.38 un
// SnackBar con acción no se cierra solo: se quedaba en pantalla aun con la
// sesión ya iniciada y, tocado una vez, su botón quedaba deshabilitado.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/view_model/reportar_view_model.dart';

/// Abre la hoja «Reportar» con [titulo] («Reportar reseña») y, al cerrarla,
/// avisa cómo quedó en el ScaffoldMessenger de [context]. Sin sesión
/// ([conSesion] en false) solo pide iniciarla y, si acepta, llama a
/// [alIniciarSesion].
Future<void> abrirReporte(
  BuildContext context, {
  required String titulo,
  required EnvioReporte enviar,
  bool conSesion = true,
  VoidCallback? alIniciarSesion,
}) async {
  if (!conSesion) {
    final iniciar = await pedirSesionParaReportar(
      context,
      conBoton: alIniciarSesion != null,
    );
    if (iniciar && context.mounted) alIniciarSesion?.call();
    return;
  }
  final avisos = ScaffoldMessenger.of(context);
  final resultado = await showModalBottomSheet<ResultadoReporte>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => HojaReporte(titulo: titulo, enviar: enviar),
  );
  if (resultado == null) return;
  avisos
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          resultado == ResultadoReporte.enviado
              ? ReportarViewModel.gracias
              : ReportarViewModel.yaReportado,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// El diálogo que pide iniciar sesión para reportar; true si eligió
/// «Iniciar sesión». Sin [conBoton] solo informa.
Future<bool> pedirSesionParaReportar(
  BuildContext context, {
  bool conBoton = true,
}) async {
  final iniciar = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: const Text(ReportarViewModel.tituloSesion),
      content: const Text(ReportarViewModel.pideSesion),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(contexto, false),
          child: Text(conBoton ? 'Ahora no' : 'Entendido'),
        ),
        if (conBoton)
          FilledButton(
            onPressed: () => Navigator.pop(contexto, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.pierVerdeRelleno,
            ),
            child: const Text(ReportarViewModel.iniciarSesion),
          ),
      ],
    ),
  );
  return iniciar ?? false;
}

class HojaReporte extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; si no, la hoja crea el suyo.
  const HojaReporte({
    required this.titulo,
    required this.enviar,
    super.key,
    this.viewModel,
  });

  final String titulo;
  final EnvioReporte enviar;
  final ReportarViewModel? viewModel;

  /// El botón para mandarlo.
  static const textoEnviar = 'Enviar reporte';

  @override
  State<HojaReporte> createState() => _HojaReporteState();
}

class _HojaReporteState extends State<HojaReporte> {
  // El State es dueño del ViewModel (lo crea y lo libera).
  late final ReportarViewModel _vm =
      widget.viewModel ?? ReportarViewModel(enviar: widget.enviar);

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final resultado = await _vm.enviar();
    if (resultado != null && mounted) Navigator.pop(context, resultado);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(LucideIcons.x),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Text(
              '¿Por qué lo reportas? El equipo de Pier lo revisará. Quien '
              'lo publicó no sabrá quién lo reportó.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            RadioGroup<MotivoReporte>(
              groupValue: _vm.motivo,
              onChanged: _vm.enviando ? (_) {} : _vm.elegir,
              child: Column(
                children: [
                  for (final motivo in MotivoReporte.values)
                    RadioListTile<MotivoReporte>(
                      value: motivo,
                      title: Text(motivo.etiqueta),
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              onChanged: _vm.escribir,
              enabled: !_vm.enviando,
              maxLength: maxDetalleReporte,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Detalle (opcional)',
                hintText: 'Cuéntanos qué pasa',
                border: OutlineInputBorder(),
              ),
            ),
            if (_vm.error case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  error,
                  style: const TextStyle(color: AppColors.error, fontSize: 13),
                ),
              ),
            FilledButton(
              onPressed: _vm.puedeEnviar ? () => unawaited(_enviar()) : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.pierVerdeRelleno,
                minimumSize: const Size.fromHeight(48),
              ),
              child: _vm.enviando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(HojaReporte.textoEnviar),
            ),
          ],
        ),
      ),
    ),
  );
}
