import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/pedidos/helpers/estado_cliente.dart';
import 'package:distribuidora/screens/pedidos/pedido_detalle_screen.dart';
import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Usuario extends AuthProvider {
  final String rol;
  _Usuario(this.rol);

  @override
  User? get user => User.fromJson({
    'id': 1,
    'name': 'Ana',
    'usernick': 'ana',
    'email': 'ana@test.com',
    'activo': true,
    'roles': [rol],
  });
}

Pedido _pedido(String estado, [String? motivo]) => Pedido.fromJson({
  'id': 5,
  'numero': 'PRO-5',
  'estado': estado,
  'cliente_id': 1,
  'subtotal': 10,
  'total': 10,
  'observaciones_rechazo': motivo,
  'created_at': '2026-12-31T08:00:00Z',
});

class _Pedidos extends PedidoProvider {
  Pedido actual;
  final respuesta = Completer<bool>();
  String? motivo;
  _Pedidos(String estado) : actual = _pedido(estado);

  @override
  Pedido? get pedidoActual => actual;

  @override
  String? get errorMessage => null;

  @override
  Future<void> loadPedido(int id) async {}

  @override
  Future<bool> anularProforma(int proformaId, String motivo) {
    this.motivo = motivo;
    return respuesta.future;
  }
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  late _Pedidos pedidos;

  Future<void> abrir(
    WidgetTester tester,
    String rol, [
    String estado = 'PENDIENTE',
  ]) async {
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    pedidos = _Pedidos(estado);
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Usuario(rol)),
          ChangeNotifierProvider<PedidoProvider>(create: (_) => pedidos),
        ],
        child: const MaterialApp(home: PedidoDetalleScreen(pedidoId: 5)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (rol, accion, aviso, cargando) in [
    ('cliente', 'Anular pedido', 'Pedido anulado', 'Anulando tu pedido…'),
    (
      'preventista',
      'Rechazar pedido',
      'Pedido rechazado',
      'Rechazando el pedido y avisando al cliente…',
    ),
    (
      'admin',
      'Rechazar pedido',
      'Pedido rechazado',
      'Rechazando el pedido y avisando al cliente…',
    ),
  ]) {
    testWidgets('$rol: $accion, con motivo', (tester) async {
      await abrir(tester, rol);
      await tester.tap(find.text(accion));
      await tester.pumpAndSettle();
      final confirmar = find.widgetWithText(FilledButton, accion);
      await tester.tap(confirmar);
      await tester.pumpAndSettle();
      expect(find.text('Escribe el motivo'), findsOneWidget);
      expect(pedidos.motivo, isNull);

      await tester.enterText(find.byType(TextField), ' Ya no ');
      await tester.tap(confirmar);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(pedidos.motivo, 'Ya no');
      expect(find.text(cargando), findsOneWidget);

      pedidos.actual = _pedido('RECHAZADA', 'Ya no');
      pedidos.respuesta.complete(true);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(SplashCarga), findsNothing);
      expect(find.text(aviso), findsWidgets);
      // Ya no se puede de nuevo
      expect(find.text(accion), findsNothing);
    });
  }

  testWidgets('no aparece al chofer ni si ya es venta', (tester) async {
    await abrir(tester, 'chofer');
    expect(find.text('Rechazar pedido'), findsNothing);
    await abrir(tester, 'cliente', 'CONVERTIDA');
    expect(find.text('Anular pedido'), findsNothing);
  });

  test('distingue lo que anuló el cliente', () {
    final suyo = _pedido('RECHAZADA', 'Anulado por el cliente: Ya no');
    expect(suyo.motivoRechazo, 'Ya no');
    expect(EstadoCliente.dePedido(suyo).texto, 'Pedido anulado');
    final empresa = _pedido('RECHAZADA', 'Sin stock');
    expect(EstadoCliente.dePedido(empresa).texto, 'Pedido rechazado');
  });
}
