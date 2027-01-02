import 'dart:async';

import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/chofer/entrega_detalle/confirmar_entrega_venta_screen.dart';
import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Entregas extends EntregaProvider {
  final guardada = Completer<ApiResponse<void>>();

  @override
  Future<ApiResponse<List<dynamic>>> obtenerTiposPago() async => ApiResponse(
    success: true,
    message: '',
    data: [
      {'id': 1, 'codigo': 'EFECTIVO'},
      {'id': 2, 'codigo': 'TRANSFERENCIA/QR'},
    ],
  );

  @override
  Future<ApiResponse<void>> guardarVisita({
    required int entregaId,
    required int ventaId,
    int? visitaId,
    required Map<String, dynamic> datos,
  }) => guardada.future;
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  for (final bien in [true, false]) {
    testWidgets('el camión corre mientras se registra ($bien)', (tester) async {
      tester.view.physicalSize = const Size(320, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final entregas = _Entregas();
      await tester.pumpWidget(
        ChangeNotifierProvider<EntregaProvider>(
          create: (_) => entregas,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<bool>(
                      builder: (_) => ConfirmarEntregaVentaScreen(
                        entregaId: 7,
                        venta: Venta.fromJson({
                          'id': 1,
                          'numero': 'VEN-1',
                          'total': 50,
                        }),
                      ),
                    ),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rechazo total'));
      await tester.pumpAndSettle();
      // El primero es el título
      await tester.tap(find.text('Registrar entrega').last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(SplashCarga), findsOneWidget);
      expect(find.text('Registrando la entrega…'), findsOneWidget);

      entregas.guardada.complete(
        ApiResponse(success: bien, message: 'Sin conexión'),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(SplashCarga), findsNothing);
      expect(
        find.text(bien ? 'Entrega registrada' : 'Sin conexión'),
        findsOneWidget,
      );
      // Si falla se queda para intentar de nuevo
      expect(
        find.byType(ConfirmarEntregaVentaScreen),
        bien ? findsNothing : findsOneWidget,
      );
    });
  }
}
