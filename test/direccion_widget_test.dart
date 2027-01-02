import 'package:distribuidora/screens/pedidos/widgets/direccion_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> montar(WidgetTester tester, VoidCallback? onAgregar) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DireccionWidget(
              direccion: null,
              cantidadDirecciones: 0,
              onCambiar: () {},
              onAgregar: onAgregar,
            ),
          ),
        ),
      );

  testWidgets('sin permiso no ofrece agregar y explica qué hacer', (
    tester,
  ) async {
    await montar(tester, null);
    expect(find.text('Agregar dirección'), findsNothing);
    expect(find.textContaining('Comunícate con la empresa'), findsOneWidget);
  });

  testWidgets('con permiso ofrece agregar', (tester) async {
    await montar(tester, () {});
    expect(find.text('Agregar dirección'), findsOneWidget);
  });
}
