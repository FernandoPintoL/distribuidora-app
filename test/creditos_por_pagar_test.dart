import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/cliente/credito_cliente_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Creditos extends ClienteCreditoProvider {
  /// Número de venta, estado y saldo.
  final List<(String, String, double)> cuentas;
  final int diasVencido;
  int cargas = 0;
  _Creditos(this.cuentas, this.diasVencido);

  @override
  Future<void> cargarDetallesCreditoCliente(int clienteId) async {
    cargas++;
    await Future<void>.delayed(const Duration(seconds: 1));
  }

  @override
  DetallesCreditoCliente? get detallesCreditoCliente =>
      DetallesCreditoCliente.fromJson({
        'todas_las_cuentas': [
          for (final (i, (numero, estado, saldo)) in cuentas.indexed)
            <String, dynamic>{
              'id': i + 1,
              'venta_id': i + 1,
              'numero_venta': numero,
              'estado': estado,
              'monto_original': 100,
              'saldo_pendiente': saldo,
              'dias_vencido': diasVencido,
            },
        ],
      });
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  late _Creditos creditos;

  Future<void> abrir(
    WidgetTester tester,
    List<(String, String, double)> cuentas, {
    int diasVencido = 0,
  }) async {
    // 320 de ancho: el teléfono más angosto
    tester.view.physicalSize = const Size(960, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider<ClienteCreditoProvider>(
            create: (_) => creditos = _Creditos(cuentas, diasVencido),
          ),
        ],
        child: const MaterialApp(
          home: CreditoClienteScreen(clienteId: 1, clienteNombre: 'Ana'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empieza con las pendientes y las pagadas en parte', (
    tester,
  ) async {
    await abrir(tester, [
      ('V-1', 'PENDIENTE', 100),
      ('V-2', 'PARCIAL', 40),
      ('V-3', 'PAGADO', 0),
      ('V-4', 'ANULADO', 100),
    ]);
    Finder cuenta(String numero) => find.textContaining(numero);
    expect(cuenta('V-1'), findsOneWidget);
    expect(cuenta('V-2'), findsOneWidget);
    expect(find.text('Pagada en parte'), findsOneWidget);
    expect(cuenta('V-3'), findsNothing);
    expect(cuenta('V-4'), findsNothing);

    await tester.tap(find.text('Todas'));
    await tester.pumpAndSettle();
    expect(cuenta('V-3'), findsOneWidget);
    expect(cuenta('V-4'), findsOneWidget);
  });

  testWidgets('la vencida dice también si tiene pagos', (tester) async {
    await abrir(tester, [
      ('VEN20261230-7876', 'PARCIAL', 40),
      ('V-2', 'PENDIENTE', 100),
    ], diasVencido: 125);
    expect(
      find.text('Pagada en parte · Vencida hace 125 días'),
      findsOneWidget,
    );
    expect(find.text('Vencida hace 125 días'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el botón recarga una vez y conserva el filtro', (tester) async {
    await abrir(tester, [('V-1', 'PENDIENTE', 100), ('V-3', 'PAGADO', 0)]);
    await tester.ensureVisible(find.text('Pagadas'));
    await tester.tap(find.text('Pagadas'));
    await tester.pumpAndSettle();
    expect(creditos.cargas, 1);

    await tester.tap(find.byTooltip('Recargar'));
    await tester.pump();
    // Mientras carga no se puede volver a tocar, y la lista sigue a la vista
    await tester.tap(find.byTooltip('Recargar'), warnIfMissed: false);
    expect(find.textContaining('V-3'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(creditos.cargas, 2);
    expect(find.textContaining('V-3'), findsOneWidget);
    expect(find.textContaining('V-1'), findsNothing);
  });

  testWidgets('si no debe nada lo dice', (tester) async {
    await abrir(tester, [('V-3', 'PAGADO', 0)]);
    expect(find.text('No hay nada por pagar'), findsOneWidget);
  });
}
