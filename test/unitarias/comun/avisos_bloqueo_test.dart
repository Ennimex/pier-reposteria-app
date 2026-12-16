// test/unitarias/comun/avisos_bloqueo_test.dart — los avisos de bloquear y
// desbloquear (#407) no repiten el punto cuando el nombre ya lo trae: en el
// Samsung salía «Bloqueaste a Alexander H.. Ya no verás sus reseñas.».
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/more/widgets/usuarios_bloqueados_screen.dart';

void main() {
  test('el nombre con inicial no repite el punto', () {
    expect(
      avisoBloqueado('Alexander H.'),
      'Bloqueaste a Alexander H. Ya no verás sus reseñas.',
    );
    expect(
      UsuariosBloqueadosScreen.avisoDesbloqueado('Alexander H.'),
      'Desbloqueaste a Alexander H.',
    );
  });

  test('el nombre sin punto lo lleva', () {
    expect(avisoBloqueado('Ana'), 'Bloqueaste a Ana. Ya no verás sus reseñas.');
    expect(
      UsuariosBloqueadosScreen.avisoDesbloqueado('Ana'),
      'Desbloqueaste a Ana.',
    );
  });

  test('sin nombre, «este usuario»', () {
    expect(
      avisoBloqueado('  '),
      'Bloqueaste a este usuario. Ya no verás sus reseñas.',
    );
  });
}
