// lib/data/services/pasarela_stripe.dart
//
// Implementación de PasarelaPago con la Payment Sheet de Stripe.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:pier_reposteria/data/services/pasarela_pago.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';

/// Cobra con la Payment Sheet de Stripe.
class PasarelaStripe implements PasarelaPago {
  /// Esquema con el que iOS regresa a la app si el banco autentica el pago
  /// fuera de ella (3D Secure en Safari o en la app del banco): Stripe
  /// usa pierreposteria://safepay. Declarado en ios/Runner/Info.plist
  /// (CFBundleURLTypes); el plugin stripe_ios recibe la URL. Android no lo
  /// necesita: el plugin trae su propio esquema de regreso.
  static const esquemaDeRegresoIos = 'pierreposteria';

  @override
  Future<void> cobrar({
    required String clientSecret,
    required String publishableKey,
  }) async {
    try {
      Stripe.publishableKey = publishableKey;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        Stripe.urlScheme = esquemaDeRegresoIos;
      }
      await Stripe.instance.applySettings();
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'Pier Repostería',
          style: ThemeMode.light,
          appearance: PaymentSheetAppearance(
            colors: PaymentSheetAppearanceColors(
              primary: AppColors.pierVerdeRelleno,
            ),
          ),
        ),
      );
      await Stripe.instance.presentPaymentSheet();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        throw const PagoCanceladoException();
      }
      throw PagoRechazadoException(
          e.error.localizedMessage ?? 'Pago cancelado');
    }
  }
}
