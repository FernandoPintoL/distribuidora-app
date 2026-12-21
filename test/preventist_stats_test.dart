import 'package:distribuidora/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ventas del mes con centavos no impiden iniciar sesión', () {
    final datos = AuthData.fromJson({
      'user': {'id': 1, 'name': 'A', 'usernick': 'a', 'activo': true},
      'token': 't',
      'preventista_stats': {
        'sumatoria_productos_vendidos': 377357.5,
        'cantidad_total_items_vendidos': 3591.5,
      },
    });

    expect(datos.preventistaStats!.montoVendido, 377357.5);
    expect(datos.preventistaStats!.cantidadTotalItemsVendidos, 3591.5);
  });

  test('el servidor manda los montos redondos como enteros', () {
    final stats = PreventistStats.fromJson({
      'sumatoria_productos_vendidos': 20955,
      'cantidad_total_items_vendidos': 180,
    });

    expect(stats.montoVendido, 20955);
    expect(stats.cantidadTotalItemsVendidos, 180);
  });
}
