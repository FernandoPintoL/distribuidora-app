import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/home_screen.dart';
import 'package:distribuidora/screens/pedidos/pedidos_historial_screen.dart';
import 'package:distribuidora/services/pedido_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Pedidos extends PedidoService {
  int consultas = 0;

  @override
  Future<PersonasParaFiltrar?> getPersonasFiltro() async => null;

  @override
  Future<PaginatedResponse<Pedido>> getPedidosCliente({
    int page = 1,
    int perPage = 15,
    String? estado,
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    String? search,
    DateTime? fechaVencimientoDesde,
    DateTime? fechaVencimientoHasta,
    DateTime? fechaEntregaSolicitadaDesde,
    DateTime? fechaEntregaSolicitadaHasta,
    int? preventistaId,
    int? creadorId,
  }) async {
    consultas++;
    return PaginatedResponse(success: false, message: 'sin conexión');
  }
}

class _Usuario extends AuthProvider {
  @override
  User? get user =>
      User(id: 1, name: 'Ana', activo: true, roles: ['Preventista']);
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  testWidgets('la pestaña Pedidos y los enlaces del inicio abren los pedidos', (
    tester,
  ) async {
    final servicio = _Pedidos();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Usuario()),
          ChangeNotifierProvider(create: (_) => EstadosProvider()),
          ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ChangeNotifierProvider(create: (_) => ClientProvider()),
          ChangeNotifierProvider(create: (_) => CarritoProvider()),
          ChangeNotifierProvider(create: (_) => VisitaProvider()),
          ChangeNotifierProvider(
            create: (_) => PedidoProvider(pedidoService: servicio),
          ),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    // Al abrir la app no se piden: recién al entrar a la pestaña
    expect(servicio.consultas, 0);

    final barra = find.byType(NavigationBar);
    Future<void> tocar(Finder donde) async {
      await tester.tap(donde);
      await tester.pump(const Duration(seconds: 1));
    }

    int pestana() => tester.widget<NavigationBar>(barra).selectedIndex;
    Finder enBarra(String texto) =>
        find.descendant(of: barra, matching: find.text(texto));

    await tocar(enBarra('Pedidos'));
    expect(find.byType(PedidosHistorialScreen), findsOneWidget);
    expect(servicio.consultas, 1);

    await tocar(enBarra('Inicio'));
    expect(pestana(), 0);
    await tocar(find.text('Pedidos').first);
    expect(pestana(), 1);
  });
}
