// lib/ui/core/ui/whatsapp.dart
//
// Abre un chat de WhatsApp (wa.me) con el número del negocio, como lo hace
// «Escríbenos por WhatsApp» de Contacto, y avisa si el teléfono no pudo.
import 'package:flutter/material.dart';
import 'package:pier_reposteria/config/business_info.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';

/// El verde oficial del botón de WhatsApp.
const Color colorWhatsApp = Color(0xFF25D366);

/// Enlace a WhatsApp con [numero] (solo dígitos con lada; por omisión el
/// del negocio) y [mensaje] ya escrito.
Uri enlaceWhatsApp({String? numero, String mensaje = 'Hola, tengo una pregunta'}) =>
    Uri.parse('https://wa.me/${numero ?? BusinessInfo.whatsappNumero}'
        '?text=${Uri.encodeComponent(mensaje)}');

/// Abre WhatsApp con [enlaceWhatsApp]. Si no se pudo, lo avisa en [context].
Future<void> abrirWhatsApp(
  BuildContext context, {
  String? numero,
  String mensaje = 'Hola, tengo una pregunta',
}) async {
  final uri = enlaceWhatsApp(numero: numero, mensaje: mensaje);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('No se pudo abrir WhatsApp', style: TextStyle(color: AppColors.textoSobreError)),
      backgroundColor: AppColors.error,
      behavior: SnackBarBehavior.floating,
    ));
  }
}
