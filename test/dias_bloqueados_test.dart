import 'package:flutter_test/flutter_test.dart';
import 'package:distribuidora/services/datetime_util_service.dart';
import 'package:distribuidora/services/dias_bloqueados_service.dart';

String _iso(DateTime f) => f.toIso8601String().substring(0, 10);

DiasBloqueados _bloquear(Iterable<DateTime> dias) => DiasBloqueados.fromJson({
  'data': [
    for (final d in dias) {'fecha': _iso(d), 'motivo': 'Feriado'},
  ],
});

void main() {
  test('lee los días y su motivo, ignorando la hora', () {
    final dias = _bloquear([DateTime(2027, 1, 1)]);
    expect(dias.contiene(DateTime(2027, 1, 1, 15, 30)), isTrue);
    expect(dias.motivo(DateTime(2027, 1, 1)), 'Feriado');
    expect(dias.contiene(DateTime(2027, 1, 2)), isFalse);
    expect(dias.siguienteLibre(DateTime(2027, 1, 1)), DateTime(2027, 1, 2));
  });

  test('una respuesta inesperada no bloquea nada', () {
    expect(DiasBloqueados.fromJson(null).contiene(DateTime.now()), isFalse);
    expect(DiasBloqueados.fromJson({'data': 1}).contiene(DateTime.now()), isFalse);
  });

  // 2026-12-26 es sábado
  final sabado = DateTime(2026, 12, 26, 10);
  Map<String, DateTime> fechas(DiasBloqueados dias) =>
      DateTimeUtilService.obtenerFechasParaEntrega(dias, ahora: sabado);

  test('domingo habilitado: el sábado se ofrece mañana', () {
    expect(fechas(const DiasBloqueados()), {
      'Hoy': DateTime(2026, 12, 26),
      'Mañana': DateTime(2026, 12, 27),
    });
  });

  test('domingo bloqueado: el sábado se ofrece el lunes', () {
    expect(fechas(_bloquear([DateTime(2026, 12, 27)])), {
      'Hoy': DateTime(2026, 12, 26),
      'Lunes': DateTime(2026, 12, 28),
    });
  });

  test('salta varios días bloqueados seguidos, aunque cambie el año', () {
    final dias = _bloquear([
      for (var i = 27; i <= 32; i++) DateTime(2026, 12, i),
    ]);
    expect(fechas(dias)['Sábado'], DateTime(2027, 1, 2));
  });
}
