import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/pedidos/pedidos_historial_screen.dart';
import 'package:distribuidora/screens/pedidos/widgets/pedidos_filtros.dart';
import 'package:distribuidora/services/pedido_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

typedef _Consulta = ({DateTime? hechos, DateTime? entrega, String? busqueda});


class _Pedidos extends PedidoService {
  final consultas = <_Consulta>[];
  String? estado;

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
    expect(fechaHasta, fechaDesde);
    expect(fechaEntregaSolicitadaHasta, fechaEntregaSolicitadaDesde);
    this.estado = estado;
    consultas.add((
      hechos: fechaDesde,
      entrega: fechaEntregaSolicitadaDesde,
      busqueda: search,
    ));
    return PaginatedResponse.fromJson({
      'success': true,
      'message': '',
      'data': {
        'current_page': 1,
        'data': <dynamic>[],
        'last_page': 1,
        'per_page': 15,
        'total': 0,
      },
    }, Pedido.fromJson);
  }
}

class _Estados extends EstadosProvider {
  @override
  Future<void> loadEstadosYEstadisticas({bool refresh = false}) async {}
  @override
  Future<void> refreshEstadisticas() async {}
}

class _Usuario extends AuthProvider {
  final String rol;
  _Usuario(this.rol);

  @override
  User? get user => User(id: 1, name: 'Ana', activo: true, roles: [rol]);
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  final hoy = PedidosFechas.hoy();
  late _Pedidos servicio;

  Future<void> abrir(
    WidgetTester tester,
    String rol, {
    Object? argumento,
  }) async {
    servicio = _Pedidos();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => _Usuario(rol)),
          ChangeNotifierProvider<EstadosProvider>(create: (_) => _Estados()),
          ChangeNotifierProvider(
            create: (_) => PedidoProvider(pedidoService: servicio),
          ),
        ],
        child: MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute(
            settings: RouteSettings(arguments: argumento),
            builder: (_) => const PedidosHistorialScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('el cliente empieza con las entregas de hoy y puede ver todo', (
    tester,
  ) async {
    await abrir(tester, 'Cliente');
    expect(servicio.consultas, [(hechos: null, entrega: hoy, busqueda: null)]);
    expect(find.text('No tienes entregas para hoy'), findsOneWidget);

    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(servicio.consultas.last, (
      hechos: null,
      entrega: null,
      busqueda: null,
    ));
  });

  testWidgets('el botón recarga con los mismos filtros', (tester) async {
    await abrir(tester, 'cliente');
    await tester.tap(find.byTooltip('Recargar'));
    await tester.pumpAndSettle();
    expect(servicio.consultas, hasLength(2));
    expect(servicio.consultas.last, servicio.consultas.first);
  });

  for (final rol in ['cliente', 'Preventista']) {
    testWidgets('Atrasados quita la fecha de hoy ($rol)', (tester) async {
      await abrir(tester, rol);
      await tester.tap(find.text('Atrasados'));
      await tester.pumpAndSettle();
      expect(servicio.estado, 'atrasados');
      expect(servicio.consultas.last.entrega, isNull);
    });
  }

  testWidgets('buscar encuentra pedidos de otros días', (tester) async {
    await abrir(tester, 'cliente');
    await tester.enterText(find.byType(TextField), '#120');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(servicio.consultas.last, (
      hechos: null,
      entrega: null,
      busqueda: '120',
    ));
  });

  testWidgets('al volver a la app el mismo día conserva el filtro', (
    tester,
  ) async {
    await abrir(tester, 'cliente');
    for (final estado in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(estado);
    }
    await tester.pumpAndSettle();
    expect(servicio.consultas, hasLength(2));
    expect(servicio.consultas.last.entrega, hoy);
  });

  testWidgets('el preventista sigue empezando con las entregas de hoy', (
    tester,
  ) async {
    await abrir(tester, 'Preventista');
    expect(servicio.consultas, [(hechos: null, entrega: hoy, busqueda: null)]);
  });

  testWidgets('tras hacer un pedido se abren todos', (tester) async {
    await abrir(
      tester,
      'Preventista',
      argumento: PedidosHistorialScreen.verTodos,
    );
    expect(servicio.consultas, [(hechos: null, entrega: null, busqueda: null)]);
  });
}
