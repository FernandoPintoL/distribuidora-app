import 'package:distribuidora/models/models.dart';
import 'package:distribuidora/providers/providers.dart';
import 'package:distribuidora/screens/perfil/perfil_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Usuario extends AuthProvider {
  final String rol;
  _Usuario(this.rol);

  @override
  User? get user =>
      User(id: 1, name: 'Ana', activo: true, clienteId: 1, roles: [rol]);
}

void main() {
  dotenv.loadFromString(envString: 'BASE_URL=http://localhost');

  Future<void> abrir(WidgetTester tester, String rol) async {
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => _Usuario(rol),
        child: const MaterialApp(home: PerfilScreen()),
      ),
    );
  }

  testWidgets('el cliente no ve direcciones ni consumo de megas', (
    tester,
  ) async {
    await abrir(tester, 'Cliente');
    expect(find.text('Mis compras'), findsOneWidget);
    expect(find.text('Mis préstamos'), findsOneWidget);
    expect(find.text('Mis direcciones'), findsNothing);
    expect(find.text('Consumo de megas'), findsNothing);
  });

  testWidgets('el personal conserva el consumo de megas', (tester) async {
    await abrir(tester, 'Chofer');
    expect(find.text('Consumo de megas'), findsOneWidget);
    expect(find.text('Mis préstamos'), findsNothing);
  });
}
