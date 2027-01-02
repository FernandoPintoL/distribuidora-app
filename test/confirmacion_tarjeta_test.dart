import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/screens/chofer/entrega_detalle/widgets/entrega_venta_card.dart';
import 'package:distribuidora/screens/ventas/venta_detalle/confirmacion_tarjeta.dart';
import 'package:distribuidora/screens/ventas/widgets/venta_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

const _juan = {'id': 5, 'name': 'Juan Pérez'};

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> abrir(WidgetTester tester, Widget tarjeta) async {
    // Un celular angosto
    tester.view.physicalSize = const Size(320, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: tarjeta)),
      ),
    );
  }

  EntregaVentaConfirmacion visita(Object? quien) =>
      EntregaVentaConfirmacion.fromJson({'id': 1, 'confirmado_por': quien});

  /// La lista manda la persona como confirmadoPor; las demás, confirmado_por.
  Venta venta(String clave) => Venta.fromJson({
    'id': 1,
    'numero': 'VEN-1',
    'total': 50,
    'entregas_venta_confirmaciones': [
      {'id': 1, clave: _juan},
    ],
  });

  testWidgets('dice quién registró la entrega', (tester) async {
    await abrir(tester, ConfirmacionTarjeta(confirmacion: visita(_juan)));
    expect(find.text('Registrada por Juan Pérez'), findsOneWidget);

    await abrir(tester, ConfirmacionTarjeta(confirmacion: visita(5)));
    expect(find.textContaining('Registrada por'), findsNothing);
  });

  testWidgets('editar y eliminar solo aparecen a quien puede', (tester) async {
    await abrir(tester, ConfirmacionTarjeta(confirmacion: visita(_juan)));
    expect(find.text('Editar entrega'), findsNothing);
    expect(find.text('Eliminar entrega'), findsNothing);

    var eliminadas = 0;
    await abrir(
      tester,
      ConfirmacionTarjeta(
        confirmacion: visita(_juan),
        onEditar: () {},
        onEliminar: () => eliminadas++,
      ),
    );
    expect(find.text('Editar entrega'), findsOneWidget);
    await tester.tap(find.text('Eliminar entrega'));
    expect(eliminadas, 1);
  });

  testWidgets('las tarjetas de venta dicen quién la registró', (tester) async {
    await abrir(
      tester,
      EntregaVentaCard(
        venta('confirmado_por'),
        entregaId: 7,
        onTap: () {},
        onEntregar: null,
      ),
    );
    expect(find.text('Registrada por Juan Pérez'), findsOneWidget);

    await abrir(
      tester,
      VentaCard(venta('confirmadoPor'), onTap: () {}, conCliente: true),
    );
    expect(find.text('Entrega registrada por: Juan Pérez'), findsOneWidget);

    // Al cliente no
    await abrir(
      tester,
      VentaCard(venta('confirmadoPor'), onTap: () {}, conCliente: false),
    );
    expect(find.textContaining('registrada por'), findsNothing);
  });
}
