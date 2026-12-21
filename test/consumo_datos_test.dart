import 'package:distribuidora/models/consumo_datos.dart';
import 'package:distribuidora/screens/perfil/consumo_datos_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> tramo(DateTime f, String red, int mb) => {
  'red': red,
  'inicio': f.millisecondsSinceEpoch,
  'bajada': mb * 900000,
  'subida': mb * 100000,
};

void main() {
  final ahora = DateTime(2026, 12, 16, 15);
  ConsumoDatos crear(List<Map<String, Object>> t) =>
      ConsumoDatos.desdeTramos(t, ahora: ahora, cantidadDias: 30);

  final ejemplo = crear([
    tramo(DateTime(2026, 12, 16, 8), 'movil', 5),
    tramo(DateTime(2026, 12, 15, 8), 'movil', 30),
    tramo(DateTime(2026, 12, 15, 22), 'wifi', 12),
    tramo(DateTime(2026, 12, 13, 10), 'movil', 18),
    tramo(DateTime(2026, 10, 1), 'movil', 900), // fuera del rango
  ]);

  test('agrupa por día y estima sin contar hoy ni días sin uso', () {
    expect(ejemplo.hoy.total, 5000000);
    expect(ejemplo.diasCompletos.length, 2);
    expect(ejemplo.promedio, 30000000);
    expect(ejemplo.maximo, 42000000);
    expect(ejemplo.mbRecomendados, 60); // 42 * 1,2 = 50,4
  });

  test('sin días completos usa hoy; sin datos no estima', () {
    expect(
      crear([tramo(DateTime(2026, 12, 16, 8), 'wifi', 20)]).mbRecomendados,
      30,
    );
    expect(crear([]).hayDatos, isFalse);
  });

  test('si hoy ya superó el máximo, la recomendación lo cubre', () {
    final d = crear([
      tramo(DateTime(2026, 12, 16, 8), 'movil', 100),
      tramo(DateTime(2026, 12, 15, 8), 'movil', 10),
    ]);
    expect(d.mbRecomendados, 120);
  });

  for (final (nombre, datos) in [('datos', ejemplo), ('vacio', crear([]))]) {
    testWidgets('la pantalla entra en un teléfono angosto: $nombre', (t) async {
      t.view.physicalSize = const Size(320, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: ConsumoDatosContenido(datos: datos))),
      );
      expect(t.takeException(), isNull);
      expect(
        find.text(datos.hayDatos ? '60 MB' : 'Sin datos aún'),
        findsOneWidget,
      );
      if (datos.hayDatos) expect(find.text('Ayer'), findsOneWidget);
    });
  }
}
