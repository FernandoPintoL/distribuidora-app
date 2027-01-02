import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../models/navigation_item.dart';
import '../cliente/widgets/home/home_estilo.dart';

/// Clase base abstracta para todas las pantallas de home por rol
///
/// Proporciona:
/// - Estructura común Scaffold
/// - Gestión de navegación por índice
/// - Métodos abstractos para customización por rol
/// - Métodos helper comunes
abstract class BaseHomeScreen extends StatefulWidget {
  const BaseHomeScreen({super.key});
}

abstract class BaseHomeScreenState<T extends BaseHomeScreen> extends State<T> {
  late int _currentIndex;

  /// Índice del tab visible
  int get currentIndex => _currentIndex;

  /// Lista de items de navegación (definida por subclases)
  List<NavigationItem> get navigationItems;

  /// Lista de pantallas/widgets (definida por subclases)
  List<Widget> get screens;

  /// AppBar personalizado (definido por subclases)
  PreferredSizeWidget? get appBar;

  /// FloatingActionButton opcional (null por defecto)
  FloatingActionButton? get floatingActionButton => null;

  /// Drawer opcional (null por defecto)
  Widget? get drawer => null;

  /// EndDrawer opcional (null por defecto)
  Widget? get endDrawer => null;

  /// Bottom sheet adicional (null por defecto)
  Widget? get bottomSheet => null;

  /// Color de fondo (null por defecto, usa el del tema)
  Color? get backgroundColor => null;

  /// Callback cuando se cambia el índice de navegación
  void onNavigationItemTapped(int index) {
    if (mounted) {
      setState(() => _currentIndex = index);
      navigationItems[index].onTap?.call();
    }
  }

  /// Navega a un índice específico
  void navigateToIndex(int index) {
    if (index >= 0 && index < navigationItems.length) {
      onNavigationItemTapped(index);
    }
  }

  /// Obtiene el item de navegación actual
  NavigationItem get currentNavigationItem => navigationItems[_currentIndex];

  /// Obtiene la pantalla actual
  Widget get currentScreen => screens[_currentIndex];

  /// Barra inferior: la pestaña elegida va con relleno sobre una píldora dorada
  Widget buildBottomNavigationBar() {
    final suave = HomeEstilo.textoSuave(context);
    final acento = HomeEstilo.acento(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          iconTheme: WidgetStateProperty.resolveWith(
            (estados) => IconThemeData(
              color: estados.contains(WidgetState.selected)
                  ? AppColors.primaryDark
                  : suave,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith((estados) {
            final elegido = estados.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: elegido ? FontWeight.w700 : FontWeight.w500,
              color: elegido ? acento : suave,
            );
          }),
        ),
        child: NavigationBar(
          height: 68,
          elevation: 0,
          backgroundColor: Theme.of(context).colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AppColors.secondaryLight,
          selectedIndex: _currentIndex,
          onDestinationSelected: onNavigationItemTapped,
          destinations: [
            for (final item in navigationItems)
              NavigationDestination(
                icon: Icon(item.outlinedIcon ?? item.icon),
                selectedIcon: Icon(item.icon),
                label: item.label,
              ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = 0;
    // Cargar datos iniciales (puede ser sobrescrito por subclases)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadInitialData();
    });
  }

  /// Cargar datos iniciales (puede ser sobrescrito por subclases)
  Future<void> loadInitialData() async {
    // Por defecto no hace nada
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      drawer: drawer,
      endDrawer: endDrawer,
      // ✅ OPTIMIZADO: Usar IndexedStack para preservar estado de tabs
      // en lugar de screens[_currentIndex] que destruye/recrea widgets
      body: IndexedStack(
        index: _currentIndex,
        children: [
          // Las pestañas ocultas no gastan batería en animaciones
          for (final (i, pantalla) in screens.indexed)
            TickerMode(enabled: i == _currentIndex, child: pantalla),
        ],
      ),
      bottomNavigationBar: buildBottomNavigationBar(),
      floatingActionButton: floatingActionButton,
      backgroundColor: backgroundColor,
      bottomSheet: bottomSheet,
    );
  }
}
