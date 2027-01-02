import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/ventas/venta_detalle_screen.dart';
import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Usuario extends AuthProvider {
  final List<String> roles;
  _Usuario(this.roles);

  @override
  User? get user => User.fromJson({
    'id': 1,
    'name': 'Ana',
    'usernick': 'ana',
    'email': 'ana@test.com',
    'activo': true,
    'roles': roles,
  });
}

class _Ventas extends VentasProvider {
  int visitas = 1;

  @override
  Venta? get ventaDetalle => Venta.fromJson({
    'id': 1,
    'numero': 'VEN-1',
    'total': 50,
    'entregas_venta_confirmaciones': [
      for (var i = 0; i < visitas; i++) {'id': 9, 'venta_id': 1},
    ],
  });

  @override
  Future<void> loadVentaDetalle(int ventaId) async {}
}

class _Entregas extends EntregaProvider {
  final eliminada = Completer<ApiResponse<void>>();
  (int, int)? pedida;

  @override
  Future<ApiResponse<void>> eliminarVisita({
    required int ventaId,
    required int visitaId,
  }) {
    pedida = (ventaId, visitaId);
    return eliminada.future;
  }
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');
  late _Ventas ventas;
  late _Entregas entregas;

  Future<void> abrir(WidgetTester tester, String rol) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ventas = _Ventas();
    entregas = _Entregas();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => _Usuario(rol.split(',')),
          ),
          ChangeNotifierProvider<VentasProvider>(create: (_) => ventas),
          ChangeNotifierProvider<EntregaProvider>(create: (_) => entregas),
        ],
        child: const MaterialApp(home: VentaDetalleScreen(ventaId: 1)),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final bien in [true, false]) {
    testWidgets('el camión corre mientras se elimina ($bien)', (tester) async {
      await abrir(tester, 'chofer');
      await tester.tap(find.text('Eliminar entrega'));
      await tester.pumpAndSettle();
      expect(entregas.pedida, isNull);
      await tester.tap(find.text('Eliminar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(entregas.pedida, (1, 9));
      expect(find.byType(SplashCarga), findsOneWidget);
      expect(find.text('Eliminando la entrega registrada…'), findsOneWidget);

      if (bien) ventas.visitas = 0;
      entregas.eliminada.complete(
        ApiResponse(success: bien, message: 'Sin conexión'),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(SplashCarga), findsNothing);
      expect(
        find.text(bien ? 'Entrega eliminada' : 'Sin conexión'),
        findsOneWidget,
      );
      expect(
        find.text('Eliminar entrega'),
        bien ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('el preventista no edita ni elimina', (tester) async {
    await abrir(tester, 'preventista');
    expect(find.text('Entregas registradas'), findsOneWidget);
    expect(find.text('Editar entrega'), findsNothing);
    expect(find.text('Eliminar entrega'), findsNothing);
  });

  testWidgets('el preventista no registra otra entrega', (tester) async {
    await abrir(tester, 'preventista');
    expect(find.text('Entregas registradas'), findsOneWidget);
    expect(find.text('Registrar otra entrega'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    // Con otro rol que sí puede, ser preventista no le quita nada
    for (final rol in ['chofer', 'preventista,admin']) {
      await abrir(tester, rol);
      expect(find.text('Registrar otra entrega'), findsOneWidget);
      expect(find.text('Eliminar entrega'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
