import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/screens/pedidos/helpers/estado_cliente.dart';
import 'package:distribuidora/screens/pedidos/widgets/pedido_card.dart';
import 'package:distribuidora/screens/pedidos/widgets/recorrido_pedido.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _venta(
  String? logistico, {
  bool dePedido = true,
  String documento = 'APROBADO',
  String? visita,
}) => {
  'id': 95,
  'numero': 'V-95',
  'total': 100,
  'subtotal': 100,
  'fecha': '2026-12-29',
  'proforma_id': dePedido ? 120 : null,
  if (logistico != null)
    'estado_logistica': {'id': 1, 'codigo': logistico, 'nombre': 'Interno'},
  'estado_documento': {'id': 1, 'codigo': documento, 'nombre': documento},
  if (visita != null)
    'confirmaciones': [
      {'id': 1, 'entrega_id': 1, 'venta_id': 95, 'tipo_entrega': visita},
    ],
};

Pedido _pedido(String estado, {Map<String, dynamic>? venta}) =>
    Pedido.fromJson({
      'id': 120,
      'numero': 'P-120',
      'total': 100,
      'subtotal': 100,
      'created_at': '2026-12-28T10:00:00Z',
      'estado_logistica': {
        'id': 1,
        'codigo': estado,
        'nombre': 'Interno',
        'categoria': 'proforma',
      },
      'venta_id': venta == null ? null : 95,
      'venta': venta,
    });

void main() {
  String? texto(Map<String, dynamic> venta) =>
      EstadoCliente.deVenta(Venta.fromJson(venta))?.texto;

  test('mientras no se aprueba es un pedido', () {
    final pedido = _pedido('PENDIENTE');
    expect(EstadoCliente.compraDe(pedido), isNull);
    expect(EstadoCliente.dePedido(pedido).texto, 'Esperando aprobación');
    expect(EstadoCliente.dePedido(_pedido('RECHAZADA')).problema, isTrue);
  });

  test('aprobado es una compra y sigue su entrega', () {
    final pedido = _pedido('CONVERTIDA', venta: _venta('EN_TRANSITO'));
    expect(EstadoCliente.compraDe(pedido), 95);
    expect(EstadoCliente.dePedido(pedido).texto, 'En tránsito');
    expect(texto(_venta('ENTREGADO')), 'Entregado');
    expect(texto(_venta('PREPARACION_CARGA')), 'Preparando tu entrega');
  });

  test('la visita del chofer vale más que un estado atrasado', () {
    expect(texto(_venta('SIN_REPORTE', visita: 'COMPLETA')), 'Entregado');
    expect(texto(_venta('SIN_ENTREGA', visita: 'COMPLETA')), 'Entregado');
    expect(texto(_venta('SIN_REPORTE')), 'Entrega por confirmar');
    expect(
      texto(_venta('SIN_ENTREGA', visita: 'CON_NOVEDAD')),
      'Por programar entrega',
    );
  });

  test('anulada manda sobre la entrega', () {
    expect(texto(_venta('ENTREGADO', documento: 'ANULADO')), 'Compra anulada');
    expect(texto(_venta('ANULADA')), 'Compra anulada');
  });

  test('una compra directa sin entrega no tiene nada que seguir', () {
    expect(texto(_venta('SIN_ENTREGA', dePedido: false)), isNull);
  });

  Future<void> montar(WidgetTester tester, Widget hijo) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: hijo)),
    ),
  );

  Widget recorrido(Pedido pedido) => RecorridoPedido(
    estado: EstadoCliente.dePedido(pedido),
    pedidoId: pedido.id,
    compraId: EstadoCliente.compraDe(pedido),
    retiro: false,
  );

  testWidgets('el recorrido separa pedido y compra', (tester) async {
    await montar(
      tester,
      recorrido(_pedido('CONVERTIDA', venta: _venta('EN_TRANSITO'))),
    );
    expect(find.text('Pedido #120'), findsOneWidget);
    expect(find.text('Ya es tu compra #95'), findsOneWidget);
    expect(find.text('En tránsito'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
    // Explica dónde va y qué falta
    expect(find.textContaining('Ya salió en el vehículo'), findsOneWidget);
    expect(find.text('Recibes tus productos'), findsOneWidget);

    await montar(
      tester,
      recorrido(_pedido('CONVERTIDA', venta: _venta('ENTREGADO'))),
    );
    expect(find.text('Sale en el vehículo de reparto'), findsNothing);
    expect(find.text('Pedido #120'), findsOneWidget);

    // Rechazado: no promete lo que seguía
    await montar(tester, recorrido(_pedido('RECHAZADA')));
    expect(find.text('Pedido rechazado'), findsOneWidget);
    expect(find.text('Entregado'), findsNothing);
  });

  testWidgets('la tarjeta cambia para el cliente, no para la empresa', (
    tester,
  ) async {
    final pedido = _pedido('CONVERTIDA', venta: _venta('EN_TRANSITO'));
    await montar(tester, PedidoCard(pedido: pedido, onTap: () {}));
    expect(find.text('Compra #95'), findsOneWidget);
    expect(find.text('En tránsito'), findsOneWidget);
    expect(find.textContaining('Ya salió en el vehículo'), findsOneWidget);

    await montar(
      tester,
      PedidoCard(pedido: pedido, onTap: () {}, conCliente: true),
    );
    expect(find.text('Pedido #120'), findsOneWidget);
    expect(find.text('Interno'), findsOneWidget);
    expect(find.textContaining('Ya salió en el vehículo'), findsNothing);
  });
}
