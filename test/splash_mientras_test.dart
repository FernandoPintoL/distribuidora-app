import 'dart:async';

import 'package:distribuidora/widgets/splash_carga.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Completer<bool> tarea;
  Object? resultado;

  Future<void> empezar(WidgetTester tester) async {
    tarea = Completer();
    resultado = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              try {
                resultado = await SplashCarga.mientras(
                  context,
                  'Descargando…',
                  tarea.future,
                );
              } catch (_) {
                resultado = 'falló';
              }
            },
            child: const Text('bajar'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('bajar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Descargando…'), findsOneWidget);
  }

  testWidgets('el camión se va al terminar', (tester) async {
    await empezar(tester);
    tarea.complete(true);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(SplashCarga), findsNothing);
    expect(find.text('bajar'), findsOneWidget);
    expect(resultado, true);
  });

  testWidgets('también se va si falla', (tester) async {
    await empezar(tester);
    tarea.completeError('sin red');
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(SplashCarga), findsNothing);
    expect(resultado, 'falló');
  });

  testWidgets('si se sale con atrás, no cierra la pantalla de debajo', (
    tester,
  ) async {
    await empezar(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SplashCarga), findsNothing);
    tarea.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('bajar'), findsOneWidget);
    expect(resultado, true);
  });
}
