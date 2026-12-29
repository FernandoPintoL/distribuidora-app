import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/providers.dart';
import '../services/consumo_datos_service.dart';
import '../services/role_based_router.dart';
import 'realtime_notifications_listener.dart';
import 'splash_carga.dart';
import '../screens/screens.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with WidgetsBindingObserver {
  late final AuthProvider _authProvider;
  int? _ultimoUsuarioId;

  /// Solo al abrir la app, mientras se restaura la sesión guardada.
  /// No se usa authProvider.isLoading: también se activa al iniciar y cerrar
  /// sesión, y eso reemplazaba el login por la pantalla de carga.
  bool _restaurandoSesion = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authProvider = context.read<AuthProvider>();
    _ultimoUsuarioId = _authProvider.user?.id;
    _authProvider.addListener(_onCambioDeSesion);
    _checkAuthStatus();
  }

  @override
  void dispose() {
    _authProvider.removeListener(_onCambioDeSesion);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al cerrar sesión o cambiar de usuario, limpiar los datos del anterior.
  /// Centralizado aquí para que aplique a cualquier logout (perfil, chofer,
  /// sesión expirada).
  void _onCambioDeSesion() {
    final actual = _authProvider.user?.id;
    if (actual == _ultimoUsuarioId) return;

    final habiaUsuario = _ultimoUsuarioId != null;
    _ultimoUsuarioId = actual;

    if (habiaUsuario) {
      context.read<NotificationProvider>().reset();
    }
    // Al entrar un usuario, enviar ya aunque se haya enviado hace poco:
    // el consumo del teléfono queda a nombre de quien tiene la sesión
    if (actual != null) {
      ConsumoDatosService().reportar(forzar: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _authProvider.isLoggedIn) {
      ConsumoDatosService().reportar();
    }
  }

  Future<void> _checkAuthStatus() async {
    final authProvider = context.read<AuthProvider>();

    try {
      try {
        await authProvider.loadUser().timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            // debugPrint('⏱️ Auth load timed out after 10 seconds');
            return false;
          },
        );
      } catch (e) {
        debugPrint('❌ Error during auth load: $e');
      }
    } catch (e) {
      // If there's an error loading user, ensure loading state is cleared
      debugPrint('❌ Error loading user: $e');
    } finally {
      if (mounted) setState(() => _restaurandoSesion = false);
    }
    if (authProvider.isLoggedIn) {
      ConsumoDatosService().reportar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        // debugPrint(
        //   '🔄 AuthWrapper build - isLoading: ${authProvider.isLoading}, isLoggedIn: ${authProvider.isLoggedIn}',
        // );

        // Build the appropriate screen
        late Widget screen;

        if (_restaurandoSesion) {
          screen = const SplashCarga();
        } else if (authProvider.isLoggedIn) {
          // Use RoleBasedRouter to determine appropriate home screen
          final user = authProvider.user;
          final homeScreen = RoleBasedRouter.getHomeScreen(user);

          /* debugPrint(
            '🏠 Navegando a ${homeScreen.runtimeType} (rol: ${RoleBasedRouter.getRoleDescription(user)})',
          ); */

          // Wrap with RealtimeNotificationsListener for WebSocket notifications
          screen = RealtimeNotificationsListener(child: homeScreen);
        } else {
          /* debugPrint('🔐 Navegando a LoginScreen'); */
          screen = const LoginScreen();
        }

        // Fundido corto al pasar de la carga al login o al inicio
        return Scaffold(
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: KeyedSubtree(
              key: ValueKey(
                _restaurandoSesion
                    ? 'carga'
                    : authProvider.isLoggedIn
                    ? 'inicio'
                    : 'login',
              ),
              child: screen,
            ),
          ),
        );
      },
    );
  }
}
