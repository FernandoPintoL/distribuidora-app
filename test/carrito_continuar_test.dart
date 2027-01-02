import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/carrito/carrito_helpers.dart';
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
  @override
  bool get cumpleMinimoUnidades => true;
}

class _Clientes extends ClientProvider {
  final respuesta = Completer<Client?>();

  @override
  Future<Client?> getClient(int id) => respuesta.future;
}

class _Pedidos extends PedidoService {
  final respuesta = Completer<List<Pedido>>();

  @override
  Future<List<Pedido>> getPedidosPorRecibir(int clienteId) => respuesta.future;
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  late _Clientes clientes;
  late _Pedidos pedidos;
  Object? recibidos;

  /// Abre el carrito y toca Continuar; queda el camión a la vista.
  Future<void> continuar(WidgetTester tester, {bool conPedidos = true}) async {
    clientes = _Clientes();
    pedidos = _Pedidos();
    if (conPedidos) pedidos.respuesta.complete(const []);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Usuario()),
          ChangeNotifierProvider<CarritoProvider>(create: (_) => _Carrito()),
          ChangeNotifierProvider<ClientProvider>(create: (_) => clientes),
        ],
        child: MaterialApp(
          routes: {
            '/resumen-pedido': (context) {
              recibidos = ModalRoute.of(context)!.settings.arguments;
              return const Scaffold(body: Text('resumen'));
            },
          },
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => continuarCompra(context, pedidos: pedidos),
                child: const Text('Continuar'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Continuar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashCarga), findsOneWidget);
  }

  testWidgets('el camión corre hasta que abre el resumen', (tester) async {
    await continuar(tester);
    clientes.respuesta.complete(Client(id: 7, nombre: 'Ana', activo: true));
    await tester.pumpAndSettle();
    expect(find.text('resumen'), findsOneWidget);
    expect(recibidos, isA<List<Pedido>>());

    // Atrás lleva al carrito, no a la carga
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Continuar'), findsOneWidget);
    expect(find.byType(SplashCarga), findsNothing);
  });

  testWidgets('espera los pedidos previos, pero no más de 3 segundos', (
    tester,
  ) async {
    await continuar(tester, conPedidos: false);
    clientes.respuesta.complete(Client(id: 7, nombre: 'Ana', activo: true));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashCarga), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('resumen'), findsOneWidget);
    expect(recibidos, isNull);
  });

  testWidgets('si falla vuelve al carrito y avisa', (tester) async {
    await continuar(tester);
    clientes.respuesta.complete(null);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashCarga), findsNothing);
    expect(find.textContaining('No se pudo cargar'), findsOneWidget);
  });

  testWidgets('con atrás se cancela', (tester) async {
    await continuar(tester);
    await tester.binding.handlePopRoute();
    clientes.respuesta.complete(Client(id: 7, nombre: 'Ana', activo: true));
    await tester.pumpAndSettle();
    expect(find.text('resumen'), findsNothing);
    expect(find.text('Continuar'), findsOneWidget);
  });
}
