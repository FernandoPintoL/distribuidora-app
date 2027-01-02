import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/pedidos/resumen_pedido_screen.dart';
import 'package:distribuidora/services/pedido_service.dart';
import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Usuario extends AuthProvider {
  @override
  User? get user =>
      User(id: 1, name: 'Ana', activo: true, clienteId: 7, roles: ['cliente']);
}

class _Carrito extends CarritoProvider {
  @override
  bool get isEmpty => false;
}

class _Pedidos extends PedidoService {
  final respuesta = Completer<ApiResponse<Pedido>>();
  int enviados = 0;

  @override
  Future<ApiResponse<Pedido>> crearPedido({
    required int clienteId,
    required List<Map<String, dynamic>> items,
    required String tipoEntrega,
    required DateTime fechaProgramada,
    int? direccionId,
    TimeOfDay? horaInicio,
    TimeOfDay? horaFin,
    String? observaciones,
    String politicaPago = 'CONTRA_ENTREGA',
  }) {
    enviados++;
    return respuesta.future;
  }
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  late _Pedidos pedidos;
  late Offset boton;

  /// Abre el resumen sobre el inicio y confirma; queda el camión a la vista.
  Future<void> confirmar(WidgetTester tester) async {
    pedidos = _Pedidos();
    final carrito = _Carrito()
      ..setClienteSeleccionado(
        Client(
          id: 7,
          nombre: 'Ana',
          activo: true,
          direcciones: [
            ClientAddress(id: 3, direccion: 'Calle 1', esPrincipal: true),
          ],
        ),
      );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Usuario()),
          ChangeNotifierProvider<CarritoProvider>.value(value: carrito),
          ChangeNotifierProvider(create: (_) => ClientProvider()),
        ],
        child: MaterialApp(
          routes: {
            '/pedido-creado': (_) => const Scaffold(body: Text('creado')),
          },
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  settings: const RouteSettings(arguments: <Pedido>[]),
                  builder: (_) => ResumenPedidoScreen(pedidoService: pedidos),
                ),
              ),
              child: const Text('inicio'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('inicio'));
    await tester.pumpAndSettle();
    expect(find.byType(SplashCarga), findsNothing);
    boton = tester.getCenter(find.text('Confirmar pedido'));
    await tester.tapAt(boton);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Enviando el pedido…'), findsOneWidget);
  }

  testWidgets('no se puede salir ni confirmar dos veces mientras se envía', (
    tester,
  ) async {
    await confirmar(tester);
    await tester.binding.handlePopRoute();
    await tester.tapAt(boton);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashCarga), findsOneWidget);
    expect(pedidos.enviados, 1);

    pedidos.respuesta.complete(
      ApiResponse(
        success: true,
        message: '',
        data: Pedido.fromJson({
          'id': 120,
          'numero': 'P-120',
          'cliente_id': 7,
          'total': 10,
          'subtotal': 10,
          'items': <dynamic>[],
          'estado': 'PENDIENTE',
          'created_at': '2026-12-31T10:00:00Z',
        }),
      ),
    );
    // El camión sigue mientras entra la pantalla siguiente
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashCarga), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('creado'), findsOneWidget);
  });

  testWidgets('si falla vuelve el resumen con el motivo', (tester) async {
    await confirmar(tester);
    pedidos.respuesta.complete(
      ApiResponse(success: false, message: 'Sin conexión'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashCarga), findsNothing);
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Confirmar pedido'), findsOneWidget);
  });
}
