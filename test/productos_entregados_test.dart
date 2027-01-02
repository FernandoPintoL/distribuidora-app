import 'package:distribuidora/models/api_response.dart';
import 'package:distribuidora/models/producto_agrupado.dart';
import 'package:distribuidora/providers/entrega_provider.dart';
import 'package:distribuidora/widgets/chofer/productos_agrupados_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Entregas extends EntregaProvider {
  final List<Map<String, dynamic>> productos;
  _Entregas(this.productos);

  @override
  Future<ApiResponse<ProductosAgrupados>> obtenerProductosAgrupados(
    int entregaId,
  ) async => ApiResponse(
    success: true,
    message: '',
    data: ProductosAgrupados.fromJson({
      'cantidad_total': 33,
      'productos': productos,
    }),
  );
}

Map<String, dynamic> _venta(int id, int cantidad, int dada, String estado) => {
  'venta_id': id,
  'cantidad': cantidad,
  'cantidad_entregada': dada,
  'estado_entrega': estado,
  'cliente_nombre': 'Cliente $id',
};

Map<String, dynamic> _producto(int id, int total, int dadas, int no) => {
  'producto_id': id,
  'producto_nombre': 'Producto $id',
  'cantidad_total': total,
  'cantidad_entregada': dadas,
  'cantidad_no_entregada': no,
  'subtotal': 100,
  'ventas': [_venta(1, 5, 2, 'PARCIAL'), _venta(2, 6, 0, 'PENDIENTE')],
};

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> abrir(
    WidgetTester tester,
    List<Map<String, dynamic>> productos,
  ) async {
    // Un celular angosto
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<EntregaProvider>(
        create: (_) => _Entregas(productos),
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProductosAgrupadsWidget(entregaId: 7),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cuenta lo entregado en total, por producto y por cliente', (
    tester,
  ) async {
    await abrir(tester, [_producto(1, 23, 10, 11), _producto(2, 10, 10, 0)]);
    expect(find.text('20 de 33 entregadas'), findsOneWidget);
    expect(find.text('10 de 23 entregadas'), findsOneWidget);
    expect(find.text('10 de 10 entregadas'), findsOneWidget);
    // En el total y en el producto 1; el 2 está completo
    expect(find.text('Faltan 2'), findsNWidgets(2));
    expect(find.text('11 no entregadas'), findsNWidgets(2));

    await tester.tap(find.text('Producto 1'));
    await tester.pumpAndSettle();
    expect(find.text('2 de 5'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
  });

  testWidgets('antes de la primera visita solo muestra la carga', (
    tester,
  ) async {
    await abrir(tester, [_producto(1, 33, 0, 0)]);
    expect(find.text('33 unidades'), findsOneWidget);
    expect(find.textContaining('entregadas'), findsNothing);
  });
}
