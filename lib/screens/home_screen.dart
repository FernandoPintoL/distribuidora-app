import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/navigation_item.dart';
import '../providers/providers.dart';
import '../widgets/widgets.dart';
import 'base/base_home_screen.dart';
import 'clients/client_list_screen.dart';
import 'pedidos/pedidos_historial_screen.dart';
import 'perfil/perfil_screen.dart';
import 'preventista/dashboard_preventista.dart';

/// Pantalla principal para usuarios con rol ADMIN/PREVENTISTA
class HomeScreen extends BaseHomeScreen {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends BaseHomeScreenState<HomeScreen> {
  static const int _tabInicio = 0;
  static const int _tabPedidos = 1;
  static const int _tabClientes = 2;

  final _inicioKey = GlobalKey<DashboardPreventistaState>();
  final _clientesKey = GlobalKey<ClientListScreenState>();

  /// Los pedidos se cargan recién al abrir su pestaña
  bool _pedidosAbiertos = false;

  @override
  List<NavigationItem> get navigationItems => [
    NavigationItem(
      icon: Icons.home,
      outlinedIcon: Icons.home_outlined,
      label: 'Inicio',
    ),
    NavigationItem(
      icon: Icons.receipt_long,
      outlinedIcon: Icons.receipt_long_outlined,
      label: 'Pedidos',
    ),
    NavigationItem(
      icon: Icons.people,
      outlinedIcon: Icons.people_outlined,
      label: 'Clientes',
    ),
    NavigationItem(
      icon: Icons.person,
      outlinedIcon: Icons.person_outlined,
      label: 'Perfil',
    ),
  ];

  @override
  List<Widget> get screens => [
    DashboardPreventista(
      key: _inicioKey,
      onVerClientes: () => navigateToIndex(_tabClientes),
      onVerPedidos: () => navigateToIndex(_tabPedidos),
    ),
    if (_pedidosAbiertos)
      const PedidosHistorialScreen(enTab: true)
    else
      const SizedBox.shrink(),
    ClientListScreen(key: _clientesKey, enTab: true),
    const PerfilScreen(enTab: true),
  ];

  /// El inicio trae su propia cabecera; los demás tabs usan la barra común.
  @override
  PreferredSizeWidget? get appBar => currentIndex == _tabInicio
      ? null
      : CustomGradientAppBar(
          title: switch (currentIndex) {
            _tabPedidos => 'Pedidos',
            _tabClientes => 'Clientes',
            _ => 'Mi perfil',
          },
          actions: const [NotificationBadgeAction(), CartBadgeAction()],
        );

  @override
  Future<void> loadInitialData() async {
    if (!mounted) return;
    // Los dos manejan sus propios errores
    await Future.wait([
      context.read<NotificationProvider>().loadStats(),
      context.read<PedidoProvider>().loadStats(),
    ]);
  }

  @override
  void onNavigationItemTapped(int index) {
    final volvioAlInicio = index == _tabInicio && currentIndex != _tabInicio;
    if (index == _tabPedidos) _pedidosAbiertos = true;
    super.onNavigationItemTapped(index);
    if (volvioAlInicio) _inicioKey.currentState?.refrescar();

    // Los clientes se cargan recién al abrir su pestaña
    if (index == _tabClientes) {
      _clientesKey.currentState?.cargarSiHaceFalta();
    }
  }
}
