// test/unitarias/comun/bloqueos_repository_test.dart — los usuarios
// bloqueados viven en el celular, una lista por cuenta (#407): del más
// reciente al más viejo, sin repetidos, sin mezclar cuentas, y si lo
// guardado está dañado la lista queda vacía sin tronar.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository_local.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';
import 'package:shared_preferences/shared_preferences.dart';

UsuarioBloqueado _u(String id, {String nombre = 'Luis P.', int dia = 1}) =>
    UsuarioBloqueado(id: id, nombre: nombre, desde: DateTime(2026, 12, dia));

List<String> _ids(List<UsuarioBloqueado> lista) =>
    lista.map((u) => u.id).toList();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('sin nada guardado, la lista está vacía', () async {
    expect(await BloqueosRepositoryLocal().bloqueados('1'), isEmpty);
  });

  test('guarda nombre y fecha, del más reciente al más viejo', () async {
    final repo = BloqueosRepositoryLocal();

    await repo.bloquear('1', _u('8', dia: 3));
    await repo.bloquear('1', _u('9', nombre: 'Marta R.', dia: 10));

    final lista = await repo.bloqueados('1');
    expect(_ids(lista), ['9', '8']);
    expect(lista.first.nombre, 'Marta R.');
    expect(lista.first.desde, DateTime(2026, 12, 10));
  });

  test('bloquear dos veces al mismo lo deja una vez, con la fecha nueva', () async {
    final repo = BloqueosRepositoryLocal();

    await repo.bloquear('1', _u('8', dia: 3));
    await repo.bloquear('1', _u('8', dia: 12));

    final lista = await repo.bloqueados('1');
    expect(_ids(lista), ['8']);
    expect(lista.single.desde, DateTime(2026, 12, 12));
  });

  test('desbloquear lo quita; sin nadie, se borra la llave', () async {
    final repo = BloqueosRepositoryLocal();
    await repo.bloquear('1', _u('8'));
    await repo.bloquear('1', _u('9'));

    await repo.desbloquear('1', '8');
    expect(_ids(await repo.bloqueados('1')), ['9']);

    await repo.desbloquear('1', '9');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(BloqueosRepositoryLocal.llave('1')), isFalse);
  });

  test('cada cuenta tiene su lista: no se mezclan', () async {
    final repo = BloqueosRepositoryLocal();

    await repo.bloquear('1', _u('8'));
    await repo.bloquear('2', _u('9'));
    await repo.desbloquear('2', '8');

    expect(_ids(await repo.bloqueados('1')), ['8']);
    expect(_ids(await repo.bloqueados('2')), ['9']);
    expect(await repo.bloqueados('3'), isEmpty);
  });

  test('sin cuenta no guarda nada', () async {
    final repo = BloqueosRepositoryLocal();

    await repo.bloquear('', _u('8'));

    expect(await repo.bloqueados(''), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), isEmpty);
  });

  test('lo guardado dañado se toma como lista vacía', () async {
    SharedPreferences.setMockInitialValues({
      BloqueosRepositoryLocal.llave('1'): 'no es json',
      BloqueosRepositoryLocal.llave('2'): jsonEncode({'id': '8'}),
      BloqueosRepositoryLocal.llave('3'): jsonEncode([
        {'nombre': 'Sin id'},
        'texto suelto',
        {'id': 8, 'nombre': 'Luis P.', 'desde': 'no es fecha'},
      ]),
    });
    final repo = BloqueosRepositoryLocal();

    expect(await repo.bloqueados('1'), isEmpty);
    expect(await repo.bloqueados('2'), isEmpty);
    final rescatado = await repo.bloqueados('3');
    expect(_ids(rescatado), ['8'], reason: 'el que tiene id se conserva');
    expect(rescatado.single.nombreVisible, 'Luis P.');
  });

  test('avisa qué cuenta cambió', () async {
    final repo = BloqueosRepositoryLocal();
    final avisos = <String>[];
    final sub = repo.cambios.listen(avisos.add);
    addTearDown(sub.cancel);

    await repo.bloquear('1', _u('8'));
    await repo.desbloquear('2', '8');
    await pumpEventQueue();

    expect(avisos, ['1', '2']);
  });

  test('el nombre vacío se muestra como «Usuario sin nombre»', () {
    expect(_u('8', nombre: ' ').nombreVisible, 'Usuario sin nombre');
  });
}
