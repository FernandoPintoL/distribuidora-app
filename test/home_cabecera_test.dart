import 'package:distribuidora/screens/cliente/widgets/home/home_cabecera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> montar(WidgetTester tester, {required bool sinAnimaciones}) =>
      tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: sinAnimaciones),
            child: Scaffold(
              body: HomeCabecera(
                nombre: 'Ana',
                stats: null,
                cargandoStats: false,
                onVerPedidos: () {},
              ),
            ),
          ),
        ),
      );

  // La pantalla de prueba mide 800: detenido queda en 800 - 132 - 20
  const parada = 648.0;
  double x(WidgetTester tester) =>
      tester.getTopLeft(find.byType(CamionReparto)).dx;

  testWidgets('el camión entra, se detiene y sale', (tester) async {
    await montar(tester, sinAnimaciones: false);
    expect(x(tester), -132);
    await tester.pump(const Duration(seconds: 4));
    expect(x(tester), parada);
    await tester.pump(const Duration(milliseconds: 4900));
    expect(x(tester), greaterThan(parada + 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin animaciones el camión queda detenido', (tester) async {
    await montar(tester, sinAnimaciones: true);
    expect(x(tester), parada);
    await tester.pump(const Duration(seconds: 1));
    expect(x(tester), parada);
  });
}
