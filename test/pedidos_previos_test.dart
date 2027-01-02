import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/screens/pedidos/widgets/pedidos_filtros.dart';
import 'package:distribuidora/screens/pedidos/widgets/pedidos_previos.dart';
import 'package:distribuidora/services/pedido_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

/// Un pedido que se entrega en [dias] días. Con [venta], ya es compra.
Pedido _pedido(int id, int dias, {String estado = 'PENDIENTE', String? venta}) =>
    Pedido.fromJson({
      'id': id,
      'numero': 'P-$id',
      'cliente_id': 1,
      'subtotal': 10,
      'total': 10,
      'items': <dynamic>[],
      'estado': estado,
      'created_at': '2026-12-28T10:00:00Z',
      'fecha_entrega_solicitada': PedidosFechas.hoy(
        dias,
      ).toIso8601String().substring(0, 10),
      if (venta != null)
        'venta': {
          'id': id,
          'numero': 'V-$id',
          'proforma_id': id,
          'total': 10,
          'subtotal': 10,
          'fecha': '2026-12-28',
          'estado_logistica': {'id': 1, 'codigo': venta, 'nombre': venta},
        },
    });

class _Pedidos extends PedidoService {
  final List<Pedido> pedidos;
  _Pedidos(this.pedidos);

  @override
  Future<List<Pedido>> getPedidosPorRecibir(int clienteId) async => pedidos;
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> montar(
    WidgetTester tester,
    List<Pedido> pedidos, {
    bool propio = true,
    int? excepto,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PedidosPrevios(
            clienteId: 1,
            propio: propio,
            excepto: excepto,
            servicio: _Pedidos(pedidos),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dice cuántos tiene y para qué día', (tester) async {
    await montar(tester, [
      _pedido(122, 1),
      _pedido(121, 0, estado: 'CONVERTIDA', venta: 'PREPARACION_CARGA'),
      _pedido(120, 0),
      // Estos ya no se esperan
      _pedido(119, 0, estado: 'CONVERTIDA', venta: 'ENTREGADO'),
      _pedido(118, 0, estado: 'CONVERTIDA', venta: 'ANULADA'),
      _pedido(117, 1, estado: 'RECHAZADA'),
    ]);
    expect(find.text('Ya tienes 3 pedidos registrados'), findsOneWidget);
    expect(find.text('Para hoy: #121, #120\nPara mañana: #122'), findsOneWidget);
  });

  testWidgets('los atrasados van primero y se distinguen', (tester) async {
    await montar(tester, [
      _pedido(120, 0),
      _pedido(117, -1, estado: 'CONVERTIDA', venta: 'SIN_ENTREGA'),
      _pedido(116, -1, estado: 'CONVERTIDA', venta: 'ENTREGADO'),
    ]);
    expect(find.text('Ya tienes 2 pedidos registrados'), findsOneWidget);
    expect(
      find.text('Atrasado, era para ayer: #117\nPara hoy: #120'),
      findsOneWidget,
    );
  });

  testWidgets('con los pedidos ya traídos sale desde el principio', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PedidosPrevios(
            clienteId: 1,
            propio: true,
            pedidos: [_pedido(120, 0)],
          ),
        ),
      ),
    );
    expect(find.text('Ya tienes 1 pedido registrado'), findsOneWidget);
  });

  testWidgets('a quien atiende le habla del cliente', (tester) async {
    await montar(tester, [_pedido(120, 1)], propio: false);
    expect(
      find.text('Este cliente ya tiene 1 pedido registrado'),
      findsOneWidget,
    );
  });

  testWidgets('sin otros pedidos no muestra nada', (tester) async {
    await montar(tester, []);
    expect(find.byType(Text), findsNothing);
    // Editando el único que tiene
    await montar(tester, [_pedido(120, 1)], excepto: 120);
    expect(find.byType(Text), findsNothing);
  });
}
