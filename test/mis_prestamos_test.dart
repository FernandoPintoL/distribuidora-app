import 'package:distribuidora/models/prestamo_cliente.dart';
import 'package:distribuidora/models/prestamo_evento.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/cliente/mis_prestamos_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

const _canastilla = {
  'id': 1,
  'nombre': 'Paceña 710',
  'codigo': 'CANT-1',
  'tipo': 'CANASTILLA',
};

/// Con la forma en que responde el servidor.
class _Prestamos extends PrestamosProvider {
  final bool falla;
  final bool vacio;
  _Prestamos({this.falla = false, this.vacio = false});

  @override
  Future<({List<PrestamoCliente> clientes, List<PrestamoEvento> eventos})?>
  prestamosDelCliente(int clienteId) async {
    if (falla) return null;
    if (vacio)
      return (clientes: <PrestamoCliente>[], eventos: <PrestamoEvento>[]);
    return (
      clientes: [
        PrestamoCliente.fromJson({
          'id': 901,
          'estado': 'PARCIALMENTE_DEVUELTO',
          'monto_garantia': '100.00',
          'fecha_prestamo': '2025-12-01T04:00:00.000000Z',
          'fecha_esperada_devolucion': '2025-12-20T04:00:00.000000Z',
          'venta_id': 95,
          'detalles': [
            {
              'id': 1,
              'prestamo_cliente_id': 901,
              'prestable_id': 1,
              'cantidad_prestada': 10,
              'prestable': _canastilla,
            },
          ],
          'devoluciones': [
            {
              'id': 1,
              'estado': 'ACTIVA',
              'fecha_devolucion': '2025-12-10T04:00:00.000000Z',
              'monto_garantia_devuelta_total': '30.00',
              'monto_cobrado_daño_total': '5.00',
              'detalles': [
                {
                  'id': 1,
                  'cantidad_devuelta': 5,
                  'cantidad_dañada_total': 1,
                  'detalle_prestamo_cliente': {'id': 1},
                },
              ],
            },
          ],
        }),
        PrestamoCliente.fromJson({
          'id': 900,
          'estado': 'COMPLETAMENTE_DEVUELTO',
          'fecha_prestamo': '2025-11-01',
        }),
      ],
      eventos: [
        PrestamoEvento.fromJson({
          'id': 903,
          'estado': 'ACTIVO',
          'nombre_evento': 'Boda',
          'fecha_prestamo': '2025-12-02',
          'detalles': [
            {
              'id': 2,
              'prestamo_evento_id': 903,
              'prestable_id': 1,
              'cantidad_prestada': 4,
              'prestable': _canastilla,
            },
          ],
        }),
      ],
    );
  }
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> abrir(WidgetTester tester, _Prestamos prestamos) async {
    // 320 de ancho: el teléfono más angosto
    tester.view.physicalSize = const Size(960, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<PrestamosProvider>(
        create: (_) => prestamos,
        child: const MaterialApp(home: MisPrestamosScreen(clienteId: 1)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empieza por lo que falta devolver y suma los eventos', (
    tester,
  ) async {
    await abrir(tester, _Prestamos());
    // 10 - 5 - 1 con daño, más 4 del evento
    expect(find.text('8 unidades'), findsOneWidget);
    expect(find.text('Canastillas'), findsOneWidget);
    expect(find.text('Atrasado'), findsOneWidget);
    expect(find.textContaining('De tu compra #95'), findsOneWidget);
    expect(find.textContaining('Evento: Boda'), findsOneWidget);
    expect(find.text('Préstamo #900'), findsNothing);

    await tester.tap(find.text('1 devolución'));
    await tester.pumpAndSettle();
    expect(find.textContaining('6 × Paceña 710 (1 con daño)'), findsOneWidget);
    expect(find.textContaining('Te devolvimos Bs 30.00'), findsOneWidget);

    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(find.text('Préstamo #900'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin préstamos lo dice; si falla deja reintentar', (
    tester,
  ) async {
    await abrir(tester, _Prestamos(vacio: true));
    expect(find.text('Nada'), findsOneWidget);
    expect(find.text('No tienes préstamos registrados'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await abrir(tester, _Prestamos(falla: true));
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
