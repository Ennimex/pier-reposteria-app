// test/fakes/fake_configuracion_ios.dart — doble de ConfiguracionIos para
// AuthRepositoryRemote(ios: ...): decide si el iPhone ya tiene el cliente de
// Google sin tocar el canal nativo.
//
//   FakeConfiguracionIos()             // listo (Android, o iPhone con cliente)
//   FakeConfiguracionIos(listo: false) // iPhone sin GIDClientID
import 'package:pier_reposteria/data/services/configuracion_ios.dart';

class FakeConfiguracionIos implements ConfiguracionIos {
  FakeConfiguracionIos({this.listo = true});

  final bool listo;

  /// Cuántas veces se preguntó.
  int consultas = 0;

  @override
  Future<bool> googleListo() async {
    consultas++;
    return listo;
  }
}
