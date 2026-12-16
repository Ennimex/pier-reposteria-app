// test/unitarias/comun/reportar_view_model_test.dart — la hoja «Reportar»
// (#407): sin motivo no se envía; manda el motivo y el detalle limpio; dice
// si se envió o si ya lo había reportado; si falla, deja el aviso para
// intentarlo de nuevo; respeta los 500 caracteres del backend.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/ui/core/view_model/reportar_view_model.dart';

/// Lo que recibió el envío.
typedef _Envio = ({MotivoReporte motivo, String? detalle});

void main() {
  late List<_Envio> enviados;
  late Future<void> Function() respuesta;

  setUp(() {
    enviados = [];
    respuesta = () async {};
  });

  ReportarViewModel vm() {
    final modelo = ReportarViewModel(
      enviar: (motivo, detalle) {
        enviados.add((motivo: motivo, detalle: detalle));
        return respuesta();
      },
    );
    addTearDown(modelo.dispose);
    return modelo;
  }

  test('sin motivo no se puede enviar', () async {
    final hoja = vm();

    expect(hoja.puedeEnviar, isFalse);
    expect(await hoja.enviar(), isNull);
    expect(enviados, isEmpty);
  });

  test('manda el motivo y el detalle sin espacios de más', () async {
    final hoja = vm()
      ..elegir(MotivoReporte.spam)
      ..escribir('  Vende otra cosa  ');

    expect(await hoja.enviar(), ResultadoReporte.enviado);
    expect(enviados.single, (
      motivo: MotivoReporte.spam,
      detalle: 'Vende otra cosa',
    ));
  });

  test('el detalle en blanco va como null', () async {
    final hoja = vm()
      ..elegir(MotivoReporte.otro)
      ..escribir('   ');

    await hoja.enviar();

    expect(enviados.single.detalle, isNull);
  });

  test('si ya lo había reportado, lo dice sin error', () async {
    respuesta = () async =>
        throw const YaReportadoException('Ya reportaste esta reseña');
    final hoja = vm()..elegir(MotivoReporte.ofensivo);

    expect(await hoja.enviar(), ResultadoReporte.yaReportado);
    expect(hoja.error, isNull);
  });

  test('si falla, deja el aviso del backend y se puede reintentar', () async {
    respuesta = () async => throw const ApiException(
      'Enviaste muchos reportes seguidos. Intenta de nuevo más tarde.',
    );
    final hoja = vm()..elegir(MotivoReporte.ofensivo);

    expect(await hoja.enviar(), isNull);
    expect(
      hoja.error,
      'Enviaste muchos reportes seguidos. Intenta de nuevo más tarde.',
    );
    expect(hoja.puedeEnviar, isTrue);

    respuesta = () async {};
    expect(await hoja.enviar(), ResultadoReporte.enviado);
    expect(hoja.error, isNull);
    expect(enviados, hasLength(2));
  });

  test('un fallo que no es del backend da el aviso genérico', () async {
    respuesta = () async => throw StateError('algo raro');
    final hoja = vm()..elegir(MotivoReporte.ofensivo);

    expect(await hoja.enviar(), isNull);
    expect(hoja.error, ReportarViewModel.errorGenerico);
  });

  test('elegir otro motivo o escribir quita el aviso', () async {
    respuesta = () async => throw const ApiException('No se pudo');
    final hoja = vm()..elegir(MotivoReporte.ofensivo);
    await hoja.enviar();

    hoja.elegir(MotivoReporte.spam);
    expect(hoja.error, isNull);

    await hoja.enviar();
    hoja.escribir('más datos');
    expect(hoja.error, isNull);
  });

  test('más de 500 caracteres no se manda; 500 emojis sí', () async {
    final hoja = vm()
      ..elegir(MotivoReporte.otro)
      ..escribir('a' * (maxDetalleReporte + 1));

    expect(await hoja.enviar(), isNull);
    expect(hoja.error, ReportarViewModel.detalleLargo);
    expect(enviados, isEmpty);

    // El backend cuenta caracteres completos, no unidades UTF-16
    hoja.escribir('🎂' * maxDetalleReporte);
    expect(hoja.largoDetalle, maxDetalleReporte);
    expect(await hoja.enviar(), ResultadoReporte.enviado);
  });

  test('mientras envía, un segundo toque no manda otro', () async {
    final enCamino = Completer<void>();
    respuesta = () => enCamino.future;
    final hoja = vm()..elegir(MotivoReporte.spam);

    final primero = hoja.enviar();
    expect(hoja.enviando, isTrue);
    expect(hoja.puedeEnviar, isFalse);
    expect(await hoja.enviar(), isNull);

    enCamino.complete();
    expect(await primero, ResultadoReporte.enviado);
    expect(enviados, hasLength(1));
    expect(hoja.enviando, isFalse);
  });
}
