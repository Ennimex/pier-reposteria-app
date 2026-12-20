// test/unitarias/comun/geocodificador_service_test.dart — #227: la dirección
// que el teléfono lee en la ubicación para llenar la tarjeta «¿Entregamos
// aquí?». direccionDe toma el primer lugar con calle (con su número y su
// colonia) y, si ninguno trae calle, solo la colonia. Sin el plugin, como en
// estas pruebas, el geocodificador falla sin tronar.
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart' show Placemark;
import 'package:pier_reposteria/data/services/geocodificador_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('direccionDe', () {
    test('un lugar completo da calle, número y colonia', () {
      final d = direccionDe(const [
        Placemark(
          thoroughfare: 'Hidalgo',
          subThoroughfare: '12',
          subLocality: 'Centro',
          locality: 'Huejutla',
        ),
      ]);

      expect(d?.calle, 'Hidalgo');
      expect(d?.numero, '12');
      expect(d?.colonia, 'Centro');
    });

    test('sin número trae la calle y la colonia', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Hidalgo', subLocality: 'Centro'),
      ]);

      expect(d?.calle, 'Hidalgo');
      expect(d?.numero, isNull);
      expect(d?.colonia, 'Centro');
    });

    test('«Unnamed Road» cuenta como sin calle y toma el siguiente lugar', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Unnamed Road', subLocality: 'Atalco'),
        Placemark(
          thoroughfare: 'Juárez',
          subThoroughfare: '4',
          subLocality: 'Centro',
        ),
      ]);

      expect(d?.calle, 'Juárez');
      expect(d?.numero, '4');
      expect(d?.colonia, 'Centro');
    });

    test('«Calle sin nombre» también cuenta como sin calle', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Calle Sin Nombre', subLocality: 'Atalco'),
      ]);

      expect(d?.calle, isNull);
      expect(d?.colonia, 'Atalco');
    });

    // Así lo devolvió el geocodificador del Samsung en el centro de Huejutla
    // el 19-dic: «Calle Ninguno 1811» no es una calle.
    test('«Calle Ninguno» cuenta como sin calle y toma el siguiente lugar', () {
      final d = direccionDe(const [
        Placemark(
            thoroughfare: 'Calle Ninguno',
            subThoroughfare: '1811',
            subLocality: 'Centro'),
        Placemark(
            thoroughfare: 'Avenida Juárez',
            subThoroughfare: '12',
            subLocality: 'Centro'),
      ]);

      expect(d?.calle, 'Avenida Juárez');
      expect(d?.numero, '12');
    });

    test('una calle que solo contiene «ninguno» dentro de otra palabra sí cuenta',
        () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Ningunopolis', subThoroughfare: '3'),
      ]);

      expect(d?.calle, 'Ningunopolis');
    });

    test('sin ningún lugar con calle pero con colonia, da solo la colonia', () {
      final d = direccionDe(const [
        Placemark(locality: 'Huejutla'),
        Placemark(subLocality: 'Aviación Civil'),
        Placemark(subLocality: 'Atalco'),
      ]);

      expect(d, isNotNull);
      expect(d!.calle, isNull);
      expect(d.numero, isNull);
      expect(d.colonia, 'Aviación Civil', reason: 'la primera que aparece');
    });

    test('sin lugares, o sin calle ni colonia, da null', () {
      expect(direccionDe(const []), isNull);
      expect(
        direccionDe(const [Placemark(locality: 'Huejutla', country: 'México')]),
        isNull,
      );
    });

    test('limpia los espacios y trata los textos en blanco como faltantes', () {
      final d = direccionDe(const [
        Placemark(
          thoroughfare: '  Hidalgo  ',
          subThoroughfare: '   ',
          subLocality: ' Centro ',
        ),
      ]);

      expect(d?.calle, 'Hidalgo');
      expect(d?.numero, isNull);
      expect(d?.colonia, 'Centro');
    });

    test('una calle en blanco cuenta como sin calle', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: '   ', subLocality: 'Centro'),
        Placemark(thoroughfare: 'Reforma', subThoroughfare: '7'),
      ]);

      expect(d?.calle, 'Reforma');
      expect(d?.numero, '7');
    });

    // La ciudad decide si hay envío: el «Centro» de Pachuca no es el de
    // Huejutla.
    test('trae la ciudad y el municipio del lugar con calle', () {
      final d = direccionDe(const [
        Placemark(
          thoroughfare: 'Hidalgo',
          subThoroughfare: '12',
          subLocality: 'Centro',
          locality: 'Pachuca de Soto',
          subAdministrativeArea: 'Pachuca de Soto',
        ),
      ]);

      expect(d?.ciudad, 'Pachuca de Soto');
      expect(d?.municipio, 'Pachuca de Soto');
    });

    test('si el lugar con calle no trae ciudad ni municipio, los toma de otro',
        () {
      final d = direccionDe(const [
        Placemark(
          locality: ' Huejutla de Reyes ',
          subAdministrativeArea: 'Huejutla de Reyes',
        ),
        Placemark(
            thoroughfare: 'Juárez', subThoroughfare: '4', subLocality: 'Centro'),
      ]);

      expect(d?.calle, 'Juárez');
      expect(d?.ciudad, 'Huejutla de Reyes');
      expect(d?.municipio, 'Huejutla de Reyes');
    });

    test('con solo la colonia también trae la ciudad', () {
      final d = direccionDe(const [
        Placemark(subLocality: 'Centro', locality: 'Pachuca de Soto'),
      ]);

      expect(d?.calle, isNull);
      expect(d?.colonia, 'Centro');
      expect(d?.ciudad, 'Pachuca de Soto');
      expect(d?.municipio, isNull);
    });

    // Así respondió el geocodificador del Samsung en el centro de Pachuca el
    // 19-dic: el primer lugar trae la colonia como localidad («42000 Centro,
    // Hgo.») y los demás, la ciudad.
    test('la ciudad es la localidad que más se repite, no la del primer lugar',
        () {
      final d = direccionDe(const [
        Placemark(
            thoroughfare: 'Plaza Independencia',
            subThoroughfare: '304',
            subLocality: 'Centro',
            locality: 'Centro'),
        Placemark(
            thoroughfare: 'Calle Juan C Doria',
            subThoroughfare: '103',
            subLocality: 'Centro',
            locality: 'Pachuca de Soto'),
        Placemark(
            thoroughfare: 'Calle Plaza de la Independencia',
            subThoroughfare: '306',
            subLocality: 'Centro',
            locality: 'Pachuca de Soto'),
        Placemark(
            thoroughfare: 'Calle Ignacio Allende',
            subThoroughfare: '306',
            subLocality: 'Centro',
            locality: 'Pachuca de Soto'),
      ]);

      expect(d?.calle, 'Plaza Independencia');
      expect(d?.numero, '304');
      expect(d?.colonia, 'Centro');
      expect(d?.ciudad, 'Pachuca de Soto');
    });

    test('una localidad igual a la colonia de su lugar no cuenta como ciudad',
        () {
      final d = direccionDe(const [
        Placemark(
            thoroughfare: 'Hidalgo',
            subThoroughfare: '12',
            subLocality: 'Centro',
            locality: ' centro '),
      ]);

      expect(d?.colonia, 'Centro');
      expect(d?.ciudad, isNull);
    });

    test('con un empate, la ciudad del primero', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Hidalgo', locality: 'Huejutla de Reyes'),
        Placemark(thoroughfare: 'Juárez', locality: 'Ixcatlán'),
      ]);

      expect(d?.ciudad, 'Huejutla de Reyes');
    });

    test('sin ciudad ni municipio en ningún lugar quedan en null', () {
      final d = direccionDe(const [
        Placemark(thoroughfare: 'Hidalgo', subLocality: 'Centro'),
      ]);

      expect(d?.ciudad, isNull);
      expect(d?.municipio, isNull);
    });
  });

  test('partesDe nombra lo que trae un lugar, sin sus valores', () {
    expect(
      partesDe(const Placemark(
        thoroughfare: 'Hidalgo',
        subLocality: 'Centro',
        locality: 'Pachuca de Soto',
        subAdministrativeArea: 'Pachuca de Soto',
      )),
      'calle, colonia, ciudad, municipio',
    );
    expect(partesDe(const Placemark()), 'nada');
  });

  test('sin el plugin registrado no truena y no da una dirección', () async {
    final resultado =
        await const GeocodificadorDelTelefono().direccionEn(21.14, -98.42);

    expect(
      resultado.estado,
      anyOf(
        EstadoGeocodificacion.fallo,
        EstadoGeocodificacion.sinGeocodificador,
      ),
    );
    expect(resultado.direccion, isNull);
  }, timeout: const Timeout(Duration(seconds: 15)));
}
