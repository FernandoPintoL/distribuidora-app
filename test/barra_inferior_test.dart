import 'package:distribuidora/models/navigation_item.dart';
import 'package:distribuidora/screens/base/base_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Inicio extends BaseHomeScreen {
  const _Inicio();

  @override
  State<_Inicio> createState() => _InicioState();
}

class _InicioState extends BaseHomeScreenState<_Inicio> {
  @override
  PreferredSizeWidget? get appBar => null;

  @override
  List<NavigationItem> get navigationItems => [
    NavigationItem(
      icon: Icons.home,
      outlinedIcon: Icons.home_outlined,
      label: 'Inicio',
    ),
    NavigationItem(
      icon: Icons.inventory_2,
      outlinedIcon: Icons.inventory_2_outlined,
      label: 'Productos',
    ),
    NavigationItem(
      icon: Icons.receipt_long,
      outlinedIcon: Icons.receipt_long_outlined,
      label: 'Mis Pedidos',
    ),
    NavigationItem(
      icon: Icons.person,
      outlinedIcon: Icons.person_outlined,
      label: 'Perfil',
    ),
  ];

  @override
  List<Widget> get screens => const [
    Text('pantalla 0'),
    Text('pantalla 1'),
    Text('pantalla 2'),
    Text('pantalla 3'),
  ];
}

void main() {
  for (final brillo in Brightness.values) {
    testWidgets('cambia de pestaña en un teléfono angosto con letra grande '
        '(${brillo.name})', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brillo),
          home: const _Inicio(),
        ),
      );
      expect(find.text('pantalla 0'), findsOneWidget);
      expect(find.byIcon(Icons.home), findsOneWidget);

      await tester.tap(find.text('Mis Pedidos'));
      await tester.pumpAndSettle();
      expect(find.text('pantalla 2'), findsOneWidget);
      expect(find.byIcon(Icons.receipt_long), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
