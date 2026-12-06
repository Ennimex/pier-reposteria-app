// test/unitarias/inicio/frase_inicio_test.dart — el renglón bajo el saludo
// del Inicio: qué frases tocan según la hora, la fecha y la temporada, que no
// se repite la de la vez anterior, que el ViewModel la guarda en el teléfono
// y las reglas de las frases de lib/config/frases_inicio.dart (largo, signos y
// nada que la tienda no tenga).
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/frases_inicio.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/data/services/preferencias_service.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/home/view_model/frase_inicio.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';

/// Un día sin fecha especial.
DateTime _dia(int hora, [int minuto = 0]) => DateTime(2027, 3, 3, hora, minuto);

/// Todas las frases del archivo.
List<String> get _todas => [
      ...frasesManana,
      ...frasesTarde,
      ...frasesNoche,
      for (final frases in frasesPorTemporada.values) ...frases,
      for (final fecha in fechasEspeciales) ...fecha.frases,
    ];

/// Los momentos que juntan frases distintas: cada fecha especial y cada
/// parte del día con cada temporada (también «Pier Clásico»).
List<(String, DateTime, String)> get _momentos => [
      for (final fecha in fechasEspeciales)
        (
          fecha.nombre,
          DateTime(2027, fecha.desde.mes, fecha.desde.dia, 10),
          'normal',
        ),
      for (final (parte, ahora) in [
        ('mañana', _dia(9)),
        ('tarde', _dia(15)),
        ('noche', _dia(21)),
      ])
        for (final temporada in ['normal', ...frasesPorTemporada.keys])
          ('$parte con $temporada', ahora, temporada),
    ];

HomeViewModel _vm({
  DateTime? ahora,
  DateTime Function()? reloj,
  Random? azar,
  int semilla = 0,
}) {
  final api = FakeApiClient();
  return HomeViewModel(
    productosRepo: ProductosRepositoryRemote(api: api),
    resenasRepo: ResenasRepositoryRemote(api: api),
    configRepo: ConfiguracionRepositoryRemote(api: api),
    pedidosRepo: PedidosRepositoryRemote(api: api),
    reloj: reloj ?? () => ahora!,
    azar: azar ?? Random(semilla),
  );
}

/// Siempre la última de las que tocan: así se sabe cuál sale.
class _Ultima implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

Future<String?> _guardada() async => (await SharedPreferences.getInstance())
    .getString(PreferenciasService.fraseInicioKey);

void main() {
  group('parte del día (hora del teléfono)', () {
    for (final (hora, minuto, parte) in [
      (0, 0, ParteDelDia.noche),
      (4, 59, ParteDelDia.noche),
      (5, 0, ParteDelDia.manana),
      (11, 59, ParteDelDia.manana),
      (12, 0, ParteDelDia.tarde),
      (18, 59, ParteDelDia.tarde),
      (19, 0, ParteDelDia.noche),
      (23, 59, ParteDelDia.noche),
    ]) {
      test('a las $hora:${'$minuto'.padLeft(2, '0')} es ${parte.name}', () {
        expect(parteDelDia(_dia(hora, minuto)), parte);
      });
    }
  });

  group('fechas especiales', () {
    void cubre(String nombre, List<(int, int)> dias, List<(int, int)> fuera) {
      for (final (mes, dia) in dias) {
        for (final hora in [0, 12, 23]) {
          expect(fechaEspecialDe(DateTime(2027, mes, dia, hora))?.nombre,
              nombre,
              reason: '$dia/$mes a las $hora');
        }
      }
      for (final (mes, dia) in fuera) {
        expect(fechaEspecialDe(DateTime(2027, mes, dia, 12)), isNull,
            reason: '$dia/$mes no es fecha especial');
      }
    }

    test('Día de Reyes: solo el 6 de enero', () {
      cubre('Día de Reyes', [(1, 6)], [(1, 5), (1, 7)]);
    });

    test('14 de febrero: solo ese día', () {
      cubre('14 de febrero', [(2, 14)], [(2, 13), (2, 15)]);
    });

    test('10 de mayo: solo ese día', () {
      cubre('10 de mayo', [(5, 10)], [(5, 9), (5, 11)]);
    });

    test('Día de Muertos: del 31 de octubre al 2 de noviembre (Xantolo)', () {
      cubre('Día de Muertos', [(10, 31), (11, 1), (11, 2)],
          [(10, 30), (11, 3)]);
    });

    test('un día cualquiera no es fecha especial', () {
      expect(fechaEspecialDe(_dia(12)), isNull);
    });
  });

  group('qué frases tocan', () {
    test('en fecha especial, solo las de la fecha, aunque haya temporada', () {
      final catorce =
          fechasEspeciales.firstWhere((f) => f.nombre == '14 de febrero');
      expect(
          frasesPosibles(DateTime(2027, 2, 14, 10), temporada: 'san-valentin'),
          unorderedEquals(catorce.frases));
    });

    test('sin fecha especial, las del horario y las de la temporada', () {
      expect(frasesPosibles(DateTime(2026, 12, 15, 9), temporada: 'navidad'),
          unorderedEquals([...frasesManana, ...frasesPorTemporada['navidad']!]));
    });

    test('con «Pier Clásico», solo las del horario', () {
      expect(frasesPosibles(_dia(15), temporada: 'normal'),
          unorderedEquals(frasesTarde));
    });

    test('una temporada que la app no conoce no rompe nada', () {
      expect(frasesPosibles(_dia(21), temporada: 'inventada'),
          unorderedEquals(frasesNoche));
    });
  });

  group('elegir la frase', () {
    test('siempre sale una de las que tocan', () {
      for (var semilla = 0; semilla < 50; semilla++) {
        expect(
            frasesTarde,
            contains(elegirFraseInicio(_dia(15),
                temporada: 'normal', azar: Random(semilla))));
      }
    });

    test('nunca repite la de la vez anterior', () {
      for (final (grupo, ahora, temporada) in _momentos) {
        final posibles = frasesPosibles(ahora, temporada: temporada);
        for (final anterior in posibles) {
          for (var semilla = 0; semilla < 10; semilla++) {
            final frase = elegirFraseInicio(ahora,
                temporada: temporada,
                anterior: anterior,
                azar: Random(semilla));
            expect(frase, isNot(anterior), reason: grupo);
            expect(posibles, contains(frase), reason: grupo);
          }
        }
      }
    });

    test('con el tiempo salen todas las que tocan', () {
      final posibles = frasesPosibles(DateTime(2026, 12, 15, 9),
          temporada: 'navidad');
      final azar = Random(7);
      final vistas = <String>{};
      String? anterior;
      for (var vez = 0; vez < 200; vez++) {
        anterior = elegirFraseInicio(DateTime(2026, 12, 15, 9),
            temporada: 'navidad', anterior: anterior, azar: azar);
        vistas.add(anterior);
      }
      expect(vistas, unorderedEquals(posibles));
    });
  });

  group('HomeViewModel.elegirFrase', () {
    test('no repite la que guardó el teléfono y guarda la nueva', () async {
      for (var semilla = 0; semilla < 10; semilla++) {
        SharedPreferences.setMockInitialValues(
            {PreferenciasService.fraseInicioKey: frasesManana.first});
        final vm = _vm(ahora: _dia(9), semilla: semilla);
        var avisos = 0;
        vm.addListener(() => avisos++);

        expect(vm.frase, isNull);
        await vm.elegirFrase(temporada: 'normal');

        expect(vm.frase, isNot(frasesManana.first));
        expect(frasesManana, contains(vm.frase));
        expect(avisos, 1);
        expect(await _guardada(), vm.frase);
        vm.dispose();
      }
    });

    test('mezcla las de la temporada que le pasa la vista', () async {
      SharedPreferences.setMockInitialValues({});
      final vistas = <String>{};
      for (var semilla = 0; semilla < 40; semilla++) {
        final vm = _vm(ahora: DateTime(2026, 12, 15, 21), semilla: semilla);
        await vm.elegirFrase(temporada: 'navidad');
        vistas.add(vm.frase!);
        vm.dispose();
      }
      expect(vistas, containsAll(frasesPorTemporada['navidad']!));
      expect(vistas, containsAll(frasesNoche));
    });

    test('si se cierra antes de leer el teléfono, ya no avisa', () async {
      SharedPreferences.setMockInitialValues({});
      final vm = _vm(ahora: _dia(9));
      var avisos = 0;
      vm.addListener(() => avisos++);
      final eleccion = vm.elegirFrase(temporada: 'normal');
      vm.dispose();
      await eleccion;
      expect(avisos, 0);
    });
  });

  group('HomeViewModel.revisarFrase (al volver a la app, al recargar o al '
      'llegar la temporada)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('en otra parte del día, elige una de esa parte y la guarda', () async {
      var ahora = _dia(9);
      final vm = _vm(reloj: () => ahora, semilla: 3);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'normal');
      expect(frasesManana, contains(vm.frase));

      ahora = _dia(20, 30);
      await vm.revisarFrase(temporada: 'normal');

      expect(frasesNoche, contains(vm.frase));
      expect(await _guardada(), vm.frase);
    });

    test('mientras toca el mismo grupo, la frase se queda y no avisa',
        () async {
      var ahora = _dia(9);
      final vm = _vm(reloj: () => ahora, semilla: 5);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'navidad');
      final elegida = vm.frase;
      var avisos = 0;
      vm.addListener(() => avisos++);

      ahora = _dia(11, 59);
      await vm.revisarFrase(temporada: 'navidad');

      expect(vm.frase, elegida);
      expect(avisos, 0);
    });

    test('del 13 de febrero en la noche al 14, pasa a una del 14', () async {
      var ahora = DateTime(2027, 2, 13, 22);
      final vm = _vm(reloj: () => ahora);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'san-valentin');

      ahora = DateTime(2027, 2, 14, 8);
      await vm.revisarFrase(temporada: 'san-valentin');

      final catorce =
          fechasEspeciales.firstWhere((f) => f.nombre == '14 de febrero');
      expect(catorce.frases, contains(vm.frase));
    });

    test('del 14 al 15 de febrero, deja la frase del 14', () async {
      var ahora = DateTime(2027, 2, 14, 10);
      final vm = _vm(reloj: () => ahora);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'normal');

      ahora = DateTime(2027, 2, 15, 10);
      await vm.revisarFrase(temporada: 'normal');

      expect(frasesManana, contains(vm.frase));
    });

    test('si la temporada llega después, vuelve a elegir con ella y no repite '
        'la que había', () async {
      final vm = _vm(ahora: DateTime(2026, 12, 15, 21), azar: _Ultima());
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'normal');
      expect(vm.frase, frasesNoche.last);

      await vm.revisarFrase(temporada: 'navidad');

      expect(vm.frase, frasesPorTemporada['navidad']!.last);
      expect(await _guardada(), vm.frase);
    });

    test('si la temporada llega mientras se lee el teléfono, la primera frase '
        'ya la usa', () async {
      final vm = _vm(ahora: DateTime(2026, 12, 15, 21), azar: _Ultima());
      addTearDown(vm.dispose);
      final eleccion = vm.elegirFrase(temporada: 'normal');
      await vm.revisarFrase(temporada: 'navidad');
      await eleccion;

      expect(vm.frase, frasesPorTemporada['navidad']!.last);
    });

    test('una temporada sin frases no cuenta como cambio', () async {
      final vm = _vm(ahora: _dia(21), semilla: 2);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'normal');
      final elegida = vm.frase;

      await vm.revisarFrase(temporada: 'inventada');

      expect(vm.frase, elegida);
    });

    test('en fecha especial, cambiar la temporada no cambia la frase',
        () async {
      final vm = _vm(ahora: DateTime(2027, 1, 6, 12), semilla: 4);
      addTearDown(vm.dispose);
      await vm.elegirFrase(temporada: 'normal');
      final elegida = vm.frase;

      await vm.revisarFrase(temporada: 'dia-reyes');

      expect(vm.frase, elegida);
    });
  });

  group('las frases del archivo', () {
    test('miden 30 caracteres o menos', () {
      for (final frase in _todas) {
        expect(frase.runes.length, lessThanOrEqualTo(30), reason: frase);
      }
    });

    test('terminan en punto o son pregunta, sin admiraciones ni emojis', () {
      final permitidas = RegExp(r'^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ0-9 .,¿?]+$');
      for (final frase in _todas) {
        expect(permitidas.hasMatch(frase), isTrue, reason: frase);
        expect(frase.endsWith('.') || frase.endsWith('?'), isTrue,
            reason: frase);
        expect('¿'.allMatches(frase).length, '?'.allMatches(frase).length,
            reason: frase);
        expect(frase, isNot(startsWith('Hola')), reason: frase);
        expect(frase, isNot(startsWith('Bienvenid')), reason: frase);
      }
    });

    test('ninguna se repite', () {
      expect(_todas.toSet(), hasLength(_todas.length));
    });

    test('cada grupo tiene al menos 2, para no repetir la anterior', () {
      for (final grupo in [
        frasesManana,
        frasesTarde,
        frasesNoche,
        ...frasesPorTemporada.values,
        for (final fecha in fechasEspeciales) fecha.frases,
      ]) {
        expect(grupo.length, greaterThanOrEqualTo(2), reason: '$grupo');
      }
    });

    test('cada temporada que manda el servidor tiene sus frases', () {
      for (final tema in catalogoTemas.where((t) => t.id != 'normal')) {
        expect(frasesPorTemporada[tema.id], isNotNull, reason: tema.nombre);
      }
      for (final id in frasesPorTemporada.keys) {
        expect(temaPorId(id), isNotNull, reason: '«$id» no es una temporada');
      }
      expect(frasesPorTemporada['normal'], isNull,
          reason: '«Pier Clásico» usa solo las del horario');
    });

    test('no prometen nada que la tienda no tenga', () {
      const prohibidas = [
        'envío', 'envio', 'domicilio', 'gratis', 'descuento', 'promo',
        'oferta', 'regalo', r'$', '%', '2x1', 'nuevo', 'nueva', 'recién',
        'abierto', 'hoy mismo', 'te esperamos', 'aparta', 'reserva',
        'pide ya', 'pídelo', 'ordena', 'para hoy', 'entrega', 'te lo llevamos',
        'rosca', 'pan de muerto', 'chocolate caliente', 'ponche', 'tamal',
        'churro', 'buñuelo', 'helado', 'nieve',
      ];
      for (final frase in _todas) {
        final minusculas = frase.toLowerCase();
        for (final palabra in prohibidas) {
          expect(minusculas.contains(palabra), isFalse,
              reason: '«$frase» dice «$palabra»');
        }
      }
    });

    test('las fechas especiales no cruzan el año y van en orden', () {
      for (final fecha in fechasEspeciales) {
        final desde = fecha.desde.mes * 100 + fecha.desde.dia;
        final hasta = fecha.hasta.mes * 100 + fecha.hasta.dia;
        expect(desde, lessThanOrEqualTo(hasta), reason: fecha.nombre);
      }
    });
  });
}
