import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/app_colors.dart';
import '../providers/providers.dart';
import '../widgets/splash_carga.dart';
import 'cliente/widgets/home/home_cabecera.dart' show CamionReparto;
import 'cliente/widgets/home/home_estilo.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  /// En tablets el formulario no se estira de lado a lado.
  static const double _anchoMaximo = 480;

  final _formKey = GlobalKey<FormState>();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _iniciandoSesion = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );

    _animationController.forward();

    // Completar el usuario guardado, si lo hay
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cargarUsuarioGuardado();
    });
  }

  Future<void> _cargarUsuarioGuardado() async {
    final savedUsername = await context.read<AuthProvider>().getSavedUsername();
    if (mounted && savedUsername != null && _loginController.text.isEmpty) {
      _loginController.text = savedUsername;
    }
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Íconos de la barra de estado en blanco, sobre el azul de la cabecera
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                children: [
                  _buildCabecera(context),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: _anchoMaximo,
                          ),
                          child: _buildFormulario(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _iniciandoSesion
                    ? const SplashCarga(mensaje: 'Iniciando sesión…')
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Franja azul de marca, como la cabecera del inicio.
  Widget _buildCabecera(BuildContext context) {
    final fondo = Theme.of(context).scaffoldBackgroundColor;

    return Container(
      width: double.infinity,
      color: Theme.of(context).primaryColor,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _anchoMaximo),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset(
                              'assets/icons/icon.png',
                              width: 48,
                              height: 48,
                              cacheWidth: 192,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Distribuidora Paucara',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      Stack(
                        children: [
                          // Las ruedas quedan apoyadas sobre el borde redondeado
                          const Positioned(
                            right: 0,
                            bottom: 0,
                            child: CamionReparto(),
                          ),
                          Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(minHeight: 72),
                            padding: const EdgeInsets.only(bottom: 24),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '¡Bienvenido!',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Inicia sesión para continuar',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // El formulario entra sobre el azul con las esquinas redondeadas
            Container(
              height: 24,
              decoration: BoxDecoration(
                color: fondo,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                // Tapa la línea azul que deja el redondeo de píxeles
                boxShadow: [BoxShadow(color: fondo, offset: const Offset(0, 1))],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormulario() {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        final error = authProvider.errorMessage;

        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildUsernameField(),
                const SizedBox(height: 16),
                _buildPasswordField(),

                if (error != null && error.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildErrorMessage(error),
                ],

                const SizedBox(height: 24),
                _buildLoginButton(authProvider),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Mismo borde y radio que las tarjetas del inicio; el foco usa el acento.
  InputDecoration _decoracionCampo({
    required String label,
    required String hint,
    required IconData icono,
    Widget? sufijo,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    OutlineInputBorder borde(Color color, [double ancho = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(HomeEstilo.radio),
          borderSide: BorderSide(color: color, width: ancho),
        );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icono),
      suffixIcon: sufijo,
      prefixIconColor: WidgetStateColor.resolveWith(
        (estados) => estados.contains(WidgetState.focused)
            ? HomeEstilo.acento(context)
            : HomeEstilo.textoSuave(context),
      ),
      floatingLabelStyle: TextStyle(color: HomeEstilo.acento(context)),
      filled: true,
      fillColor: Theme.of(context).cardColor,
      border: borde(HomeEstilo.borde(context)),
      enabledBorder: borde(HomeEstilo.borde(context)),
      focusedBorder: borde(HomeEstilo.acento(context), 2),
      errorBorder: borde(colorScheme.error),
      focusedErrorBorder: borde(colorScheme.error, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }

  Widget _buildUsernameField() {
    return TextFormField(
      controller: _loginController,
      decoration: _decoracionCampo(
        label: 'Usuario o email',
        hint: 'Ingresa tu usuario',
        icono: Icons.person_outline,
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Por favor ingrese su usuario o email';
        }
        return null;
      },
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.username],
      textInputAction: TextInputAction.next,
    );
  }

  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      decoration: _decoracionCampo(
        label: 'Contraseña',
        hint: 'Ingresa tu contraseña',
        icono: Icons.lock_outline,
        sufijo: IconButton(
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            color: HomeEstilo.textoSuave(context),
          ),
          tooltip: _obscurePassword ? 'Mostrar' : 'Ocultar',
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Por favor ingrese su contraseña';
        }
        if (value.length < 6) {
          return 'La contraseña debe tener al menos 6 caracteres';
        }
        return null;
      },
      autofillHints: const [AutofillHints.password],
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _login(),
    );
  }

  Widget _buildErrorMessage(String message) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDarkMode
            ? colorScheme.errorContainer.withValues(alpha: 0.3)
            : colorScheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        border: Border.all(
          color: isDarkMode
              ? colorScheme.error.withValues(alpha: 0.5)
              : colorScheme.error.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colorScheme.error, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }

  /// Dorado con texto azul oscuro, como la franja de avisos del inicio.
  /// Mientras carga lo indica SplashCarga; el botón solo se desactiva.
  Widget _buildLoginButton(AuthProvider authProvider) {
    return SizedBox(
      height: 54,
      child: ElevatedButton(
        onPressed: authProvider.isLoading ? null : _login,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.secondary,
          foregroundColor: AppColors.primaryDark,
          disabledBackgroundColor: AppColors.secondary.withValues(alpha: 0.5),
          disabledForegroundColor: AppColors.primaryDark.withValues(
            alpha: 0.6,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HomeEstilo.radio),
          ),
          elevation: 0,
        ),
        child: const Text(
          'Iniciar sesión',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }

  void _login() async {
    if (_formKey.currentState?.validate() ?? false) {
      final authProvider = context.read<AuthProvider>();
      FocusScope.of(context).unfocus();
      setState(() => _iniciandoSesion = true);

      final exito = await authProvider.login(
        _loginController.text.trim(),
        _passwordController.text,
      );

      // Si entró, la carga sigue visible mientras AuthWrapper pasa al inicio
      if (!exito && mounted) setState(() => _iniciandoSesion = false);
    }
  }
}
