import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/pedido_provider.dart';
import 'package:distribuidora/providers/ventas_provider.dart';
import 'package:distribuidora/services/services.dart';
import 'package:distribuidora/providers/auth_provider.dart';
import 'package:distribuidora/screens/ventas/ventas_list_screen.dart';
import 'package:distribuidora/screens/ventas/widgets/venta_card.dart';
import 'package:distribuidora/screens/cliente/widgets/home/filtro_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _venta(int id, String estado) => {
  'id': id,
  'numero': 'V-$id',
  'fecha': '2026-12-29',
  'estado_logistica': {'id': 1, 'codigo': estado, 'nombre': estado},
};

/// Como en el servidor: la lista trae venta_id, el detalle solo la venta.
Pedido _pedido(int id, int venta, String estado, {bool lista = false}) =>
    Pedido.fromJson({
      'id': id,
      'numero': 'P-$id',
      'created_at': '2026-12-28T10:00:00Z',
      if (lista) 'venta_id': venta,
      'venta': _venta(venta, estado),
    });

class _Socket implements WebSocketService {
  final venta = StreamController<Map<String, dynamic>>.broadcast();
  final envio = StreamController<Map<String, dynamic>>.broadcast();
  final proforma = StreamController<Map<String, dynamic>>.broadcast();

  @override
  Stream<Map<String, dynamic>> get ventaStream => venta.stream;
  @override
  Stream<Map<String, dynamic>> get envioStream => envio.stream;
  @override
  Stream<Map<String, dynamic>> get proformaStream => proforma.stream;
  @override
  Stream<Map<String, dynamic>> get ubicacionStream => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// El pedido 95 es la venta 80 y el pedido 120 es la venta 95.
const _ventaDe = {95: 80, 120: 95};

class _Pedidos extends PedidoService {
  String estado = 'PENDIENTE_ENVIO';
  final pedidos = <int>[];
  final pendientes = <Completer<ApiResponse<Pedido>>>[];
  bool demorar = false;

  @override
  Future<ApiResponse<Pedido>> getPedido(int id) {
    pedidos.add(id);
    if (demorar) {
      pendientes.add(Completer());
      return pendientes.last.future;
    }
    return Future.value(respuesta(id, estado));
  }

  ApiResponse<Pedido> respuesta(int id, String estado) => ApiResponse(
    success: true,
    message: '',
    data: _pedido(id, _ventaDe[id]!, estado),
  );
}

class _Cliente extends AuthProvider {
  @override
  User? get user => User.fromJson({
    'id': 1,
    'name': 'Ana',
    'usernick': 'ana',
    'email': 'ana@test.com',
    'activo': true,
    'roles': ['cliente'],
  });
}

class _Ventas extends VentaService {
  String estado = 'PENDIENTE_ENVIO';
  final pedidas = <int>[];

  /// Las páginas de la lista, y cuáles se pidieron.
  List<List<int>> paginas = [];
  final paginasPedidas = <int>[];
  final etapasPedidas = <String?>[];
  Map<String, dynamic>? porEtapa;
  bool falla = false;

  @override
  Future<PersonasParaFiltrar?> getPersonasFiltro() async => null;

  @override
  Future<ApiResponse<PaginaVentas>> getVentas({
    int pagina = 1,
    String? estadoPago,
    String busqueda = '',
    DateTime? desde,
    DateTime? hasta,
    int? preventistaId,
    int? creadorId,
    String? etapa,
  }) async {
    paginasPedidas.add(pagina);
    etapasPedidas.add(etapa);
    if (falla) return ApiResponse(success: false, message: 'sin conexión');
    return ApiResponse(
      success: true,
      message: '',
      data: (
        ventas: [
          for (final id in paginas[pagina - 1])
            Venta.fromJson(_venta(id, estado)),
        ],
        total: paginas.expand((p) => p).length,
        hayMas: pagina < paginas.length,
        porEtapa: porEtapa,
      ),
    );
  }

  @override
  Future<ApiResponse<Venta>> getVenta(int ventaId) async {
    pedidas.add(ventaId);
    return ApiResponse(
      success: true,
      message: '',
      data: Venta.fromJson(_venta(ventaId, estado)),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  late _Socket socket;
  late _Pedidos servicio;
  late PedidoProvider provider;

  String? enLista(int id) => provider.pedidos
      .firstWhere((p) => p.id == id)
      .venta
      ?.estadoLogisticoObj
      ?.codigo;
  String? enDetalle() =>
      provider.pedidoActual?.venta?.estadoLogisticoObj?.codigo;

  Future<void> llega(
    StreamController<Map<String, dynamic>> canal,
    String type,
    Map<String, dynamic> data,
  ) async {
    canal.add({'type': type, 'data': data});
    await pumpEventQueue();
  }

  setUp(() async {
    socket = _Socket();
    servicio = _Pedidos();
    provider = PedidoProvider(
      pedidoService: servicio,
      webSocketService: socket,
    );
    provider.pedidos.addAll([
      _pedido(95, 80, 'PENDIENTE_ENVIO', lista: true),
      _pedido(120, 95, 'PENDIENTE_ENVIO', lista: true),
    ]);
    await provider.loadPedido(120);
    servicio.pedidos.clear();
  });
  tearDown(() => provider.dispose());

  for (final type in [
    'actualizada',
    'estado_cambio',
    'en_transito',
    'entregada',
    'problema',
  ]) {
    test('venta 95 ($type) cambia el pedido 120 y no el pedido 95', () async {
      servicio.estado = 'EN_TRANSITO';
      await llega(socket.venta, type, {'venta_id': 95});

      expect(servicio.pedidos, [120]);
      expect(enLista(120), 'EN_TRANSITO');
      expect(enDetalle(), 'EN_TRANSITO');
      expect(enLista(95), 'PENDIENTE_ENVIO');
    });
  }

  test('no cambia el detalle abierto si la venta es de otro pedido', () async {
    servicio.estado = 'ENTREGADO';
    await llega(socket.venta, 'entregada', {'venta_id': 80});

    expect(enLista(95), 'ENTREGADO');
    expect(enLista(120), 'PENDIENTE_ENVIO');
    expect(provider.pedidoActual?.id, 120);
    expect(enDetalle(), 'PENDIENTE_ENVIO');
  });

  test('convertir otro pedido no reemplaza al que está abierto', () async {
    servicio
      ..estado = 'SIN_ENTREGA'
      ..demorar = true;
    await llega(socket.proforma, 'converted', {
      'proforma_id': 95,
      'venta_id': 80,
    });
    expect(provider.isLoading, isFalse);
    servicio.pendientes.single.complete(servicio.respuesta(95, 'SIN_ENTREGA'));
    await pumpEventQueue();

    expect(enLista(95), 'SIN_ENTREGA');
    expect(provider.pedidoActual?.id, 120);
    expect(enDetalle(), 'PENDIENTE_ENVIO');
  });

  test('convertir el pedido abierto lo actualiza', () async {
    servicio.estado = 'SIN_ENTREGA';
    await llega(socket.proforma, 'converted', {
      'proforma_id': 120,
      'venta_id': 95,
    });
    expect(enDetalle(), 'SIN_ENTREGA');
    expect(enLista(95), 'PENDIENTE_ENVIO');
  });

  test('los envíos se buscan por proforma_id y nunca por envio_id', () async {
    servicio.estado = 'EN_TRANSITO';
    await llega(socket.envio, 'en_ruta', {'envio_id': 95});
    expect(servicio.pedidos, isEmpty);

    await llega(socket.envio, 'chofer_llego', {'proforma_id': 95});
    expect(servicio.pedidos, [95]);
    expect(enLista(95), 'EN_TRANSITO');
    expect(enLista(120), 'PENDIENTE_ENVIO');
  });

  test('si las respuestas llegan cruzadas vale la del último aviso', () async {
    servicio.demorar = true;
    await llega(socket.venta, 'en_transito', {'venta_id': 95});
    await llega(socket.venta, 'entregada', {'venta_id': 95});
    servicio.pendientes[1].complete(servicio.respuesta(120, 'ENTREGADO'));
    await pumpEventQueue();
    servicio.pendientes[0].complete(servicio.respuesta(120, 'EN_TRANSITO'));
    await pumpEventQueue();

    expect(enLista(120), 'ENTREGADO');
    expect(enDetalle(), 'ENTREGADO');
  });

  test(
    'el detalle de compra se recarga solo si es la venta que cambió',
    () async {
      final ventas = _Ventas();
      final detalle = VentasProvider(
        ventaService: ventas,
        webSocketService: socket,
      );
      addTearDown(detalle.dispose);
      await detalle.loadVentaDetalle(95);
      ventas
        ..estado = 'ENTREGADO'
        ..pedidas.clear();

      await llega(socket.venta, 'entregada', {'venta_id': 80});
      expect(ventas.pedidas, isEmpty);

      await llega(socket.venta, 'entregada', {'venta_id': 95});
      expect(detalle.ventaDetalle?.estadoLogisticoObj?.codigo, 'ENTREGADO');
    },
  );

  group('lista de ventas', () {
    late _Ventas ventas;

    Future<void> abrir(WidgetTester tester, {AuthProvider? como}) async {
      tester.view.physicalSize = const Size(1200, 6000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => como ?? AuthProvider()),
            ChangeNotifierProvider(
              create: (_) => VentasProvider(
                ventaService: ventas,
                webSocketService: socket,
              ),
            ),
          ],
          child: const MaterialApp(home: VentasListScreen()),
        ),
      );
      await tester.pumpAndSettle();
      ventas.paginasPedidas.clear();
    }

    Map<int, String?> enPantalla(WidgetTester tester) => {
      for (final tarjeta in tester.widgetList<VentaCard>(
        find.byType(VentaCard),
      ))
        tarjeta.venta.id: tarjeta.venta.estadoLogisticoObj?.codigo,
    };

    setUp(
      () => ventas = _Ventas()
        ..paginas = [
          [95],
          [80],
        ],
    );

    testWidgets('varios avisos seguidos la refrescan una vez, con todas sus '
        'páginas', (tester) async {
      await abrir(tester);
      expect(enPantalla(tester).keys, [95, 80]);

      ventas.estado = 'ENTREGADO';
      for (final id in [80, 95, 80]) {
        socket.venta.add({
          'type': 'entregada',
          'data': {'venta_id': id},
        });
      }
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(ventas.paginasPedidas, [1, 2]);
      expect(enPantalla(tester), {95: 'ENTREGADO', 80: 'ENTREGADO'});
    });

    testWidgets('el cliente filtra sus compras por etapa', (tester) async {
      ventas.porEtapa = {'en_transito': 4, 'entregado': 3, 'atrasados': 2};
      await abrir(tester, como: _Cliente());
      Finder chip(String nombre) => find.widgetWithText(FiltroChip, nombre);
      Future<void> tocar(String nombre) async {
        await tester.ensureVisible(chip(nombre));
        await tester.tap(chip(nombre));
        await tester.pumpAndSettle();
      }

      expect(chip('Esperando aprobación'), findsNothing);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      await tocar('Atrasadas');
      expect(ventas.etapasPedidas.last, 'atrasados');

      await tocar('En tránsito');
      expect(ventas.etapasPedidas.last, 'en_transito');

      // Recargar conserva la etapa
      ventas.paginasPedidas.clear();
      ventas.etapasPedidas.clear();
      await tester.tap(find.byTooltip('Recargar'));
      await tester.pumpAndSettle();
      expect(ventas.paginasPedidas, [1, 2]);
      expect(ventas.etapasPedidas, ['en_transito', 'en_transito']);

      // Con otro filtro las cantidades no coincidirían con la lista
      await tocar('Cualquier pago');
      expect(find.text('4'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '95');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('4'), findsNothing);

      await tocar('Todas');
      expect(ventas.etapasPedidas.last, isNull);
    });

    testWidgets('el personal no ve las etapas', (tester) async {
      await abrir(tester);
      expect(find.widgetWithText(FiltroChip, 'En tránsito'), findsNothing);
    });

    testWidgets('un pedido convertido aparece en la lista', (tester) async {
      await abrir(tester);
      ventas.paginas = [
        [96, 95],
        [80],
      ];
      socket.proforma.add({
        'type': 'converted',
        'data': {'proforma_id': 121, 'venta_id': 96},
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(enPantalla(tester).keys, [96, 95, 80]);
    });

    testWidgets('si no se puede refrescar queda lo que había', (tester) async {
      await abrir(tester);
      ventas.falla = true;
      socket.venta.add({
        'type': 'entregada',
        'data': {'venta_id': 95},
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(ventas.paginasPedidas, [1]);
      expect(enPantalla(tester).keys, [95, 80]);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
